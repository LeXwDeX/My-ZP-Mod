#!/usr/bin/env python3
"""Verify a started server: build, preset, workshop readiness, mod order.

Environment:
  PZ_EXPECT_JAVA_MODS  optional comma list of Java MOD jars that must load
                       (e.g. "Build42ConsoleFixes.jar,B42MPZombieCorpseFix.jar")
"""
import os
import re
import sys

import lib

ini = lib.ini()
server = lib.server_name()
logs = lib.compose_logs()
build = lib.build_version()

if "*** SERVER STARTED" not in logs:
    raise SystemExit("SERVER STARTED marker not found")
if "version=" + build not in logs:
    raise SystemExit("Expected build %s not found in logs" % build)
if not re.search(r'server name is "%s"' % re.escape(server), logs):
    raise SystemExit('Unexpected server preset (expected "%s")' % server)

expected_items = [item for item in ini.get("WorkshopItems", "").split(";") if item]
ready_items = re.findall(r"CheckItemState -> Ready ID=(\d+)", logs)
print("Workshop ready: %d/%d" % (len(set(ready_items)), len(expected_items)))
missing_items = set(expected_items) - set(ready_items)
if missing_items:
    raise SystemExit("Workshop items did not reach Ready: " + ", ".join(sorted(missing_items)))

expected_mods = [item.lstrip("\\") for item in ini.get("Mods", "").split(";") if item]
load_events = re.findall(r"LOG\s+:\s+Mod\s+[^\r\n]*?> loading\s+([^\r\n]+)", logs)
loaded_mods = list(dict.fromkeys(item.strip() for item in load_events if item.strip() in expected_mods))
print("Configured Mod IDs loaded: %d/%d" % (len(loaded_mods), len(expected_mods)))
missing_mods = set(expected_mods) - set(loaded_mods)
if missing_mods:
    print("MOD IDs missing a Lua load marker: " + ", ".join(sorted(missing_mods)))
print("Configured MOD order matches load markers:", loaded_mods == expected_mods)
if loaded_mods != expected_mods:
    raise SystemExit("Configured order was not fully loaded")

java = sorted(set(re.findall(r"\[ZB\] added to classpath: [^\r\n]+/([^/\r\n]+\.jar)", logs)))
print("Java MODs:", ", ".join(java))
expected_java = {item.strip() for item in os.environ.get("PZ_EXPECT_JAVA_MODS", "").split(",") if item.strip()}
if expected_java and not expected_java.issubset(set(java)):
    raise SystemExit("Expected Java MODs did not all load: " + ", ".join(sorted(expected_java - set(java))))

print("Missing dependency warnings:", len(re.findall(r"required mod .* not found|missing dependency", logs, re.I)))
print("PauseEmpty:", ini.get("PauseEmpty"))
