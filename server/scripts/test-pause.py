#!/usr/bin/env python3
"""Verify PauseEmpty really freezes the world clock on an empty server."""
import re
import struct
import subprocess
import time

import lib

world = lib.ROOT / "data/Saves/Multiplayer" / lib.server_name() / "map_t.bin"
ini_path = lib.ini_path()


def rcon(command):
    return subprocess.check_output(
        ["python3", str(lib.ROOT / "deploy/rcon.py"), command], text=True, timeout=12
    ).strip()


def check_empty():
    result = rcon("players")
    match = re.search(r"players\s+connected\s*\(\s*(\d+)\s*\)", result, re.I)
    if not match or int(match[1]) != 0:
        raise RuntimeError("RCON did not report exactly zero players")
    print("RCON players: 0", flush=True)


def check_option(enabled):
    value = str(enabled).lower()
    if not re.search(r"^PauseEmpty=%s\s*$" % value, ini_path.read_text(encoding="utf-8-sig"), re.M):
        raise RuntimeError("Unexpected PauseEmpty setting, expected %s" % value)


def snapshot(label):
    check_empty()
    previous_write = world.stat().st_mtime_ns
    print("RCON save (%s): %s" % (label, rcon("save")), flush=True)
    deadline = time.monotonic() + 30
    while world.stat().st_mtime_ns == previous_write:
        if time.monotonic() >= deadline:
            raise RuntimeError("World clock file was not saved")
        time.sleep(0.25)
    time.sleep(0.5)
    with world.open("rb") as stream:
        header = stream.read(40)
    if header[:4] != b"GMTM":
        raise RuntimeError("Unrecognized map_t.bin format")
    hour, day, month, year = struct.unpack_from(">fiii", header, 24)
    print("%s: year=%d month_index=%d day_index=%d hour=%.6f" % (label, year, month, day, hour), flush=True)
    return year, month, day, hour


def ensure_world():
    """A freshly generated world has no map_t.bin until the first save."""
    if world.exists():
        return
    print("first save (%s): %s" % (lib.server_name(), rcon("save")), flush=True)
    deadline = time.monotonic() + 120
    while not world.exists():
        if time.monotonic() >= deadline:
            raise RuntimeError("World clock file missing after first save: %s" % world)
        time.sleep(1)
    time.sleep(1)


ensure_world()
# The test root inherits production's PauseEmpty (false since 2026-12-21); the check needs it on.
inherited_off = re.search(r"^PauseEmpty=false\s*$", ini_path.read_text(encoding="utf-8-sig"), re.M)
if inherited_off:
    print("inherited PauseEmpty=false:", rcon("changeoption PauseEmpty true"), flush=True)
check_option(True)
a = snapshot("paused A")
time.sleep(45)
b = snapshot("paused B")
if a != b:
    raise RuntimeError("World clock changed while empty with PauseEmpty=true")
check_empty()
try:
    print(rcon("changeoption PauseEmpty false"), flush=True)
    check_option(False)
    time.sleep(35)
    c = snapshot("unpaused control")
    if c <= b:
        raise RuntimeError("World clock did not advance during the unpaused control")
finally:
    print(rcon("changeoption PauseEmpty true"), flush=True)
    check_option(True)
d = snapshot("paused again A")
time.sleep(45)
e = snapshot("paused again B")
if d != e:
    raise RuntimeError("World clock changed after re-enabling PauseEmpty")
if inherited_off:
    print(rcon("changeoption PauseEmpty false"), flush=True)
    check_option(False)
print("PASS: empty-world freeze, advancing control, and freeze after re-enable", flush=True)
