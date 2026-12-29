#!/usr/bin/env python3
"""Merge a private vendored mod into a staged MyZombieTweaks package.

The vendored files are another author's work kept for this server only, so they live
outside this public repository and are added at package time.
Usage: vendor_overlay.py <vendored mod dir> <staged MyZombieTweaks dir>
"""
import json
import os
import re
import shutil
import sys

src, dst = sys.argv[1], sys.argv[2]
OWN_ID = {"Zamazon_Viewpoint.lua", "Zamazon_ViewpointPack.lua", "Zamazon_ViewpointShapes.lua"}
target_root = os.path.join(dst, "common", "media")
existing = {}
for root, _, files in os.walk(target_root):
    for name in files:
        path = os.path.join(root, name)
        existing[os.path.relpath(path, target_root).lower()] = path

copied = merged = 0
seen = set()
for part in ("42", "common"):
    source_root = os.path.join(src, part, "media")
    for root, _, files in os.walk(source_root):
        for name in files:
            path = os.path.join(root, name)
            rel = os.path.relpath(path, source_root)
            key = rel.lower()
            if key in seen:
                sys.exit("vendored mod ships %s twice" % rel)
            seen.add(key)
            old = existing.get(key)
            if old and name.endswith(".json") and "Translate" in rel:
                with open(path, encoding="utf-8-sig") as f:
                    table = json.load(f)
                with open(old, encoding="utf-8-sig") as f:
                    table.update(json.load(f))
                with open(old, "w", encoding="utf-8") as f:
                    json.dump(table, f, ensure_ascii=False, indent=4)
                merged += 1
            elif old and name == "sandbox-options.txt":
                with open(path, "rb") as f:
                    lines = f.read().splitlines(True)
                with open(old, "ab") as f:
                    f.write(b"\n" + b"".join(l for l in lines if not l.strip().startswith(b"VERSION")))
                merged += 1
            elif old and name == "tileGeometry.txt":
                # the game reads one such file per mod: put the tilesets of both into it
                with open(old, encoding="utf-8-sig") as f:
                    ours = f.read()
                with open(path, encoding="utf-8-sig") as f:
                    more = f.read()
                heads = [re.match(r"\s*tileGeometry\s*\{\s*VERSION = 2,\s*", t) for t in (ours, more)]
                names = [re.findall(r"^\s*name = ([^,\n]+),", t, re.M) for t in (ours, more)]
                if not all(heads) or set(names[0]) & set(names[1]):
                    sys.exit("cannot merge tileGeometry.txt: other version or the same tileset twice")
                with open(old, "w", encoding="utf-8", newline="\n") as f:
                    f.write(ours.rstrip()[:-1].rstrip() + "\n\n    " + more[heads[1].end():])
                merged += 1
            elif old:
                sys.exit("unexpected collision: %s" % rel)
            else:
                out = os.path.join(target_root, rel)
                os.makedirs(os.path.dirname(out), exist_ok=True)
                shutil.copy2(path, out)
                if name in OWN_ID:
                    with open(out, "rb") as f:
                        data = f.read()
                    with open(out, "wb") as f:
                        f.write(data.replace(b'"ZamazonTradingB42"', b'"MyZombieTweaks"'))
                copied += 1

# Linux keeps folders apart that differ only in case, Windows joins them: the installed copy would never match the package
folders = {}
for root, _, _ in os.walk(target_root):
    if folders.setdefault(root.lower(), root) != root:
        sys.exit("folders differ only in case: %s, %s" % (folders[root.lower()], root))

# every item of the vendored mod needs a Chinese name; its author adds items with an English script name only
with open(os.path.join(target_root, "lua", "shared", "Translate", "CN", "ItemName.json"), encoding="utf-8-sig") as f:
    chinese = json.load(f)
unnamed = []
for part in ("42", "common"):
    for root, _, files in os.walk(os.path.join(src, part, "media", "scripts")):
        for name in sorted(files):
            if not name.endswith(".txt"):
                continue
            module = "Base"
            with open(os.path.join(root, name), encoding="utf-8-sig") as f:
                for line in re.sub(r"/\*.*?\*/", "", f.read(), flags=re.S).splitlines():
                    found = re.match(r"\s*(module|item)\s+(\w+)\s*\{?\s*$", line)
                    if found and found[1] == "module":
                        module = found[2]
                    elif found and module + "." + found[2] not in chinese:
                        unnamed.append(module + "." + found[2])
if unnamed:
    sys.exit("vendored items without a Chinese name: " + ", ".join(unnamed))

with open(os.path.join(src, "42", "mod.info"), "rb") as f:
    wanted = [l.strip() for l in f.read().splitlines() if l.startswith((b"pack=", b"tiledef="))]
info = os.path.join(dst, "common", "mod.info")
with open(info, "rb") as f:
    body = f.read().rstrip(b"\r\n")
have = body.splitlines()
with open(info, "wb") as f:
    f.write(b"\n".join([body] + [l for l in wanted if l not in have]) + b"\n")
print("vendored: %d files copied, %d merged, %d mod.info lines" % (copied, merged, len(wanted)))
