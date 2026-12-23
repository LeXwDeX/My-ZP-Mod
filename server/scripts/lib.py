#!/usr/bin/env python3
"""Shared helpers for the server deploy scripts.

Resolves the server root, server name, ini path and container id without
hardcoding a particular environment (prod vs test). Override with:
  PZ_ROOT=/DATA/AppData/ProjectZomboid_test
  PZ_SERVER_NAME=MyZombie_test
"""
import json
import os
import re
import subprocess
from pathlib import Path

ROOT = Path(os.environ.get("PZ_ROOT") or Path(__file__).resolve().parents[1]).resolve()


def server_name():
    name = os.environ.get("PZ_SERVER_NAME")
    if name:
        return name
    compose = ROOT / "compose.yaml"
    if compose.exists():
        match = re.search(r'command:\s*\[\s*"-servername"\s*,\s*"([^"]+)"', compose.read_text(encoding="utf-8"))
        if match:
            return match.group(1)
    raise SystemExit("cannot determine server name: set PZ_SERVER_NAME")


def ini_path():
    return ROOT / "data" / "Server" / (server_name() + ".ini")


def ini():
    options = {}
    for line in ini_path().read_text(encoding="utf-8-sig").splitlines():
        if line and not line.startswith("#") and "=" in line:
            key, _, value = line.partition("=")
            options[key] = value
    return options


def container():
    try:
        cid = subprocess.check_output(["docker", "compose", "ps", "-q", "pz"], cwd=ROOT, text=True).strip()
    except subprocess.CalledProcessError as exc:
        raise SystemExit("docker compose ps failed: %s" % exc)
    if not cid:
        raise SystemExit("Project Zomboid container is stopped")
    return cid


def container_started_at():
    info = json.loads(subprocess.check_output(["docker", "inspect", container()], text=True))[0]
    return info["State"]["StartedAt"]


def compose_logs(since=None, timestamps=False):
    """Logs of the current boot only: docker keeps logs across restarts, which
    would otherwise double-count workshop/mod lines from previous sessions."""
    if since is None:
        try:
            since = container_started_at()
        except Exception:
            since = None
    args = ["docker", "compose", "logs", "--no-color"]
    if since:
        args += ["--since", since]
    if timestamps:
        args.append("--timestamps")
    args.append("pz")
    return subprocess.run(
        args, cwd=ROOT, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, check=True,
    ).stdout.decode(errors="replace")


def manifest():
    path = Path(os.environ.get("PZ_MANIFEST") or ROOT / "deploy" / "server-manifest.json")
    if not path.exists():
        raise SystemExit("manifest not found: %s" % path)
    return json.loads(path.read_text(encoding="utf-8"))


def build_version():
    return manifest().get("pz_build", "")
