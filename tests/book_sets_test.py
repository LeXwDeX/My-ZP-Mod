#!/usr/bin/env python3
"""Each skill has its own pack recipe with its five volumes, a name in every language, and the vanilla one is off."""
import json, os, re, sys
root = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "mods", "MyZombieTweaks", "common", "media")
text = open(os.path.join(root, "scripts", "MZT_BookSets.txt"), encoding="utf-8").read()
bad = []
if text.count("{") != text.count("}"): bad.append("braces")
if not re.search(r"craftRecipe PackSetOfBooks\s*\{\s*enabled = false,\s*\}", text): bad.append("vanilla recipe not off")
found = re.findall(r"craftRecipe MZTPackBooks(\w+)\s*\{(.*?)\n    \}", text, re.S)
if len({n for n, _ in found}) != 24 or len(found) != 24: bad.append("%d recipes" % len(found))
for name, body in found:
    one = "Mechanic" if name == "Mechanics" else name
    if re.findall(r"item 1 \[(\S+)\]", body) != ["Base.Book%s%d" % (one, i) for i in range(1, 6)]: bad.append(name + " volumes")
    if "item 1 Base.Book%sSet," % name not in body or "CanBeDoneInDark" not in body: bad.append(name + " output or tags")
for lang in ("CN", "CH", "EN"):
    table = json.load(open(os.path.join(root, "lua", "shared", "Translate", lang, "Recipes.json"), encoding="utf-8"))
    bad += ["%s has no name in %s" % (n, lang) for n, _ in found if not table.get("MZTPackBooks" + n)]
if bad: sys.exit("FAIL " + "; ".join(bad))
print("book_sets: OK")
