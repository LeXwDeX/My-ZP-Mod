#!/usr/bin/env python3
"""Regenerate ProjectZomboid64.json vmArgs from deploy/server-manifest.json.

Single source of truth: the manifest lists every agent, its injection channel,
version and SHA-256. This script refuses to run if a jar is missing or its hash
does not match, so "renamed the jar but forgot the config" cannot happen.

Env overrides:
  PZ_ROOT       server root (default: repo/site root this script sits in)
  PZ_MANIFEST   manifest path (default: <root>/deploy/server-manifest.json)
  PZ_XMS/PZ_XMX JVM heap (default: manifest jvm.xms/jvm.xmx)
  PZ_DRY_RUN=1  print the resulting args, write nothing
"""
import hashlib
import json
import os
from pathlib import Path

ROOT = Path(os.environ.get("PZ_ROOT") or Path(__file__).resolve().parents[1]).resolve()
MANIFEST = Path(os.environ.get("PZ_MANIFEST") or ROOT / "deploy" / "server-manifest.json")
CONFIG = ROOT / "server" / "ProjectZomboid64.json"
TOOL_OPTIONS_ENV = ROOT / "deploy" / "java-tool-options.env"

MANAGED_PREFIXES = ("-javaagent:", "-Dtsc.", "-Xms", "-Xmx", "-XX:+AlwaysPreTouch", "-Duser.home=")


def sha256(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def jar_path(agent):
    if agent["location"] == "server":
        return ROOT / "server" / agent["jar"]
    return ROOT / "deploy" / agent["jar"]


def main():
    manifest = json.loads(MANIFEST.read_text(encoding="utf-8"))
    config = json.loads(CONFIG.read_text(encoding="utf-8-sig"))

    agents = sorted(manifest["agents"], key=lambda item: item["order"])
    problems = []
    for agent in agents:
        path = jar_path(agent)
        if not path.exists():
            problems.append("missing jar: %s" % path)
        elif sha256(path) != agent["sha256"]:
            problems.append("sha256 mismatch: %s" % path)
    if problems:
        raise SystemExit("manifest/jar mismatch:\n  " + "\n  ".join(problems))

    base = [arg for arg in config["vmArgs"] if not arg.startswith(MANAGED_PREFIXES)]
    jvm = manifest.get("jvm", {})
    xms = os.environ.get("PZ_XMS") or jvm.get("xms")
    xmx = os.environ.get("PZ_XMX") or jvm.get("xmx")

    vm_agents = ["-javaagent:%s" % agent["arg"] + ("=" + agent["args"] if agent.get("args") else "")
                 for agent in agents if agent["inject"] == "vmargs"]
    tool_agents = ["-javaagent:%s" % agent["arg"] + ("=" + agent["args"] if agent.get("args") else "")
                   for agent in agents if agent["inject"] == "java_tool_options"]

    args = ([vm_agents[0]] if vm_agents else []) + base
    if xms:
        args.append("-Xms" + xms)
    if xmx:
        args.append("-Xmx" + xmx)
    if jvm.get("user_home"):
        args.append("-Duser.home=" + jvm["user_home"])
    args += vm_agents[1:]
    args += ["-D%s=%s" % (key, value) for key, value in manifest.get("system_properties", {}).items()]

    config["vmArgs"] = args
    env_line = 'export JAVA_TOOL_OPTIONS="%s"\n' % " ".join(tool_agents) if tool_agents else ""

    if os.environ.get("PZ_DRY_RUN") == "1":
        print(json.dumps(args, indent=2))
        print(env_line, end="")
        return

    CONFIG.write_text(json.dumps(config, indent=2) + "\n", encoding="utf-8")
    TOOL_OPTIONS_ENV.write_text(env_line, encoding="utf-8")
    print("agents: %d vmargs, %d java_tool_options" % (len(vm_agents), len(tool_agents)))
    for agent in agents:
        print("  %-20s %-8s %s" % (agent["name"], agent["version"], agent["inject"]))
    print("wrote %s" % CONFIG)
    if env_line:
        print("wrote %s" % TOOL_OPTIONS_ENV)


if __name__ == "__main__":
    main()
