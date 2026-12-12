#!/usr/bin/env python3
"""Minimal RCON client. Works for any compose project: resolves the ini and
container network from PZ_ROOT / PZ_SERVER_NAME instead of hardcoding them."""
import json
import socket
import struct
import subprocess
import sys
import time

import lib

options = {key: value for key, value in lib.ini().items() if key in {"RCONPort", "RCONPassword"}}
if "RCONPort" not in options or "RCONPassword" not in options:
    raise SystemExit("RCONPort/RCONPassword missing in %s" % lib.ini_path())

container = lib.container()
info = json.loads(subprocess.check_output(["docker", "inspect", container], text=True))[0]
networks = info["NetworkSettings"]["Networks"].values()
address = next(iter(networks))["IPAddress"]

# RCON starts a few seconds after "SERVER STARTED"; retry instead of failing.
deadline = time.time() + 60
while True:
    try:
        connection = socket.create_connection((address, int(options["RCONPort"])), timeout=5)
        break
    except OSError:
        if time.time() >= deadline:
            raise
        time.sleep(1)

with connection:
    with connection.makefile("rb") as incoming:
        def send(request_id, packet_type, body):
            payload = struct.pack("<ii", request_id, packet_type) + body.encode() + b"\0\0"
            connection.sendall(struct.pack("<i", len(payload)) + payload)

        def receive():
            header = incoming.read(4)
            if len(header) != 4:
                raise ConnectionError("RCON disconnected")
            size, = struct.unpack("<i", header)
            if not 10 <= size <= 1024 * 1024:
                raise ValueError("Invalid RCON packet length")
            payload = incoming.read(size)
            if len(payload) != size:
                raise ConnectionError("Incomplete RCON packet")
            request_id, packet_type = struct.unpack_from("<ii", payload)
            return request_id, packet_type, payload[8:-2]

        send(1, 3, options["RCONPassword"])
        while True:
            request_id, packet_type, _ = receive()
            if packet_type == 2:
                if request_id != 1:
                    raise SystemExit("RCON authentication rejected")
                break
        send(2, 2, sys.argv[1])
        if sys.argv[1] != "quit":
            request_id, _, body = receive()
            if request_id != 2:
                raise SystemExit("Unexpected RCON response")
            print(body.decode(errors="replace"))