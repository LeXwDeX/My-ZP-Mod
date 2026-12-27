#!/usr/bin/env python3
"""Reverse tests for tools/verify_checks.py: every assertion must pass on a good tree and fail (exit code 1) on a
broken one. Trees are built in a temporary directory; the repository is only read.
Run: python3 tests/verify_checks_test.py   (verify.sh runs it with the other tests)"""
import json
import os
import shutil
import subprocess
import sys
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))
SCRIPT = os.path.join(HERE, "..", "tools", "verify_checks.py")
LUA = os.path.join("mods", "MyZombieTweaks", "common", "media", "lua")
TR = os.path.join(LUA, "shared", "Translate")

ALLOW = "mods/MyZombieTweaks/common/media/lua/client/ListedCN.lua"


def write(root, rel, text):
    path = os.path.join(root, rel)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8", newline="\n") as handle:
        handle.write(text)


def write_json(root, lang, name, data):
    write(root, os.path.join(TR, lang, name), json.dumps(data, ensure_ascii=False, indent=2) + "\n")


def good_tree(root):
    write(root, "mods/MyZombieTweaks/common/mod.info", "name=MyZombieTweaks\nmodversion=1.2.3\n")
    write(root, "CHANGELOG.md", "# Changelog\n\n## 1.2.3（2026-12-19）\n\n- x\n\n## 1.2.2\n")
    write(root, os.path.join(LUA, "shared", "MZTCombatTuning.lua"), 'local M = {}\nMZTCombatTuning = M\nMZTCombatTuning.VERSION = "1.2.3"\n')
    write(root, "tools/cjk-literal-allowlist.txt", "# comment\n%s   # why\n" % ALLOW)
    write(root, os.path.join(LUA, "client", "ListedCN.lua"), 'local t = { a = "\\228\\184\\173\\230\\150\\135" }  -- 中文\n')
    write(root, os.path.join(LUA, "client", "Clean.lua"), '-- 注释里的中文不算\n--[[ 块注释里的中文\n也不算 ]]\nlocal s = "ascii"\n')
    cn = {"IGUI_MZT_A": "甲", "IGUI_VHSQueue_B": "乙", "ContextMenu_MyZombieTweaks_C": "丙", "IGUI_Other_D": "丁", "IGUI_PTCG_E": "戊"}
    ch = {"IGUI_MZT_A": "甲", "IGUI_VHSQueue_B": "乙", "ContextMenu_MyZombieTweaks_C": "丙", "IGUI_PTCG_E": "戊"}
    en = {"IGUI_MZT_A": "A", "IGUI_VHSQueue_B": "B", "ContextMenu_MyZombieTweaks_C": "C"}
    write(root, os.path.join(LUA, "shared", "MZTTimeScale.lua"), "MZTTimeScale = {}\nMZTTimeScale.SLOW = 5\n")
    write(root, "server/manifest.json", json.dumps({"system_properties": {"tsc.nutritionScale": "0.2", "tsc.calorieScale": "0.2"}}))
    write(root, "patches/food-rot/FoodRotAgent.java", "byte[] NEW_X = {\n (byte) 0x3d, (byte) 0xa3, (byte) 0xd7, (byte) 0x0a\n};\n")
    write_json(root, "CN", "IG_UI.json", cn)
    write_json(root, "CH", "IG_UI.json", ch)
    write_json(root, "EN", "IG_UI.json", en)
    write(root, "TRANSLATION_GLOSSARY.md", "|英文|中文|不要用|说明|\n|-|-|-|-|\n|Zombie|僵尸|丧尸、活尸||\n|Horde|尸群|||\n\n## 待改的旧文字\n\n")


def run(root, *checks):
    args = [sys.executable, SCRIPT, root]
    for name in checks:
        args += ["--check", name]
    proc = subprocess.run(args, capture_output=True, text=True, encoding="utf-8")
    return proc.returncode, proc.stdout


failures = []


def expect(name, root, checks, want_rc, needle=None):
    rc, out = run(root, *checks)
    good = rc == want_rc and (needle is None or needle in out)
    print(("PASS  " if good else "FAIL  ") + name + ("" if good else "  rc=%d\n%s" % (rc, out)))
    if not good:
        failures.append(name)


def mutate(name, checks, want_needle, change):
    root = tempfile.mkdtemp(prefix="mzt-verify-")
    try:
        good_tree(root)
        change(root)
        expect(name, root, checks, 1, want_needle)
    finally:
        shutil.rmtree(root, ignore_errors=True)


def edit(root, rel, old, new):
    path = os.path.join(root, rel)
    with open(path, encoding="utf-8") as handle:
        text = handle.read()
    assert old in text, (rel, old)
    write(root, rel, text.replace(old, new))


def drop_key(lang, key):
    def change(root):
        path = os.path.join(root, TR, lang, "IG_UI.json")
        with open(path, encoding="utf-8") as handle:
            data = json.load(handle)
        del data[key]
        write_json(root, lang, "IG_UI.json", data)
    return change


def set_key(lang, key, value):
    def change(root):
        path = os.path.join(root, TR, lang, "IG_UI.json")
        with open(path, encoding="utf-8") as handle:
            data = json.load(handle)
        data[key] = value
        write_json(root, lang, "IG_UI.json", data)
    return change


root = tempfile.mkdtemp(prefix="mzt-verify-")
try:
    good_tree(root)
    expect("good tree passes all checks", root, (), 0)
    expect("good tree: version", root, ("version",), 0, "版本一致")
    expect("good tree: cjk", root, ("cjk",), 0, "全部在白名单")
    expect("good tree: glossary", root, ("glossary",), 0, "翻译词典：2 个禁用写法")
    expect("good tree: i18n", root, ("i18n",), 0, "三语齐全")
finally:
    shutil.rmtree(root, ignore_errors=True)

# 1. versions
mutate("version: mod.info differs", ("version",), "版本不一致", lambda r: edit(r, "mods/MyZombieTweaks/common/mod.info", "1.2.3", "1.2.4"))
mutate("version: CHANGELOG first entry differs", ("version",), "版本不一致",
       lambda r: edit(r, "CHANGELOG.md", "## 1.2.3", "## 1.2.5"))
mutate("version: MZTCombatTuning.VERSION differs", ("version",), "版本不一致",
       lambda r: edit(r, os.path.join(LUA, "shared", "MZTCombatTuning.lua"), '"1.2.3"', '"1.2.2"'))
mutate("version: CHANGELOG without a version heading", ("version",), "取不到版本号",
       lambda r: write(r, "CHANGELOG.md", "# Changelog\n"))
mutate("version: missing mod.info", ("version",), "读不到 mod.info",
       lambda r: os.remove(os.path.join(r, "mods/MyZombieTweaks/common/mod.info")))

# 2. CJK literals
def add_lua(text, name="Bad.lua"):
    return lambda r: write(r, os.path.join(LUA, "client", name), text)

mutate("cjk: double-quoted literal", ("cjk",), "Bad.lua:1", add_lua('local x = "你好"\n'))
mutate("cjk: single-quoted literal", ("cjk",), "Bad.lua", add_lua("local x = '你好'\n"))
mutate("cjk: [[long]] literal", ("cjk",), "Bad.lua", add_lua("local x = [[\n你好\n]]\n"))
mutate("cjk: [==[long]==] literal", ("cjk",), "Bad.lua:2", add_lua("local a = 1\nlocal x = [==[你好]==]\n"))
mutate("cjk: decimal-escaped literal", ("cjk",), "Bad.lua", add_lua('local x = "\\228\\189\\160\\229\\165\\189"\n'))
mutate("cjk: literal after a comment line", ("cjk",), "Bad.lua:3", add_lua('-- 注释\n--[[ 块 ]]\nprint("再见")\n'))
mutate("cjk: literal in a subfolder", ("cjk",), "sub/Deep.lua", lambda r: write(r, os.path.join(LUA, "client", "sub", "Deep.lua"), 'x = "字"\n'))
mutate("cjk: comment mentioning a string does not hide a later literal", ("cjk",), "Bad.lua:2",
       add_lua('-- "ascii"\nlocal x = "字"\n'))
mutate("cjk: allowlist entry no longer has a literal", ("cjk",), "白名单过期",
       lambda r: write(r, os.path.join(LUA, "client", "ListedCN.lua"), '-- 只有注释里的中文\nlocal t = "ascii"\n'))
mutate("cjk: a listed file must use escapes", ("cjk",), "ListedCN.lua:1（游戏的 Lua 引擎只保留低字节",
       lambda r: write(r, os.path.join(LUA, "client", "ListedCN.lua"), 'local t = { a = "中文" }\n'))
mutate("cjk: a typed non-Chinese character", ("cjk",), "Bad.lua:1（游戏的 Lua 引擎只保留低字节", add_lua('local x = "a → b"\n'))
mutate("cjk: allowlist entry whose file is gone", ("cjk",), "不存在",
       lambda r: os.remove(os.path.join(r, LUA, "client", "ListedCN.lua")))
mutate("cjk: missing allowlist file", ("cjk",), "读不到白名单",
       lambda r: os.remove(os.path.join(r, "tools", "cjk-literal-allowlist.txt")))

# comments and non-CJK strings must not trigger; a listed file keeps passing
root = tempfile.mkdtemp(prefix="mzt-verify-")
try:
    good_tree(root)
    write(root, os.path.join(LUA, "client", "Quiet.lua"),
          '-- 中文注释\n--[==[ 多行\n中文 ]==]\nlocal a = "x" -- 行尾中文\nlocal b = \'it\\\'s "fine"\'\nlocal c = "a\\"b"\nlocal d = [[ascii]]\n')
    expect("cjk: comments, escaped quotes and ascii long strings are quiet", root, ("cjk",), 0)
finally:
    shutil.rmtree(root, ignore_errors=True)

# 3. own keys in three languages
mutate("glossary: a banned word", ("glossary",), "应为“僵尸”", set_key("CN", "IGUI_Other_D", "一只活尸"))
mutate("glossary: a stale exception", ("glossary",), "已过期，请删除：IGUI_Other_D",
       lambda root: write(root, "TRANSLATION_GLOSSARY.md", "|Zombie|僵尸|丧尸||\n## 待改的旧文字\n- `IGUI_Other_D`\n"))
mutate("i18n: CH lacks an own key", ("i18n",), "CH/IG_UI.json 缺 1 个自有键：IGUI_MZT_A", drop_key("CH", "IGUI_MZT_A"))
mutate("i18n: EN lacks a VHSQueue key", ("i18n",), "EN/IG_UI.json 缺 1 个自有键：IGUI_VHSQueue_B", drop_key("EN", "IGUI_VHSQueue_B"))
mutate("i18n: EN value has Chinese", ("i18n",), "EN/IG_UI.json 有 1 个自有键的值含中文：IGUI_MZT_A", set_key("EN", "IGUI_MZT_A", "甲 text"))
mutate("i18n: EN file missing", ("i18n",), "EN/IG_UI.json 缺失",
       lambda r: os.remove(os.path.join(r, TR, "EN", "IG_UI.json")))
mutate("i18n: CH file missing", ("i18n",), "CH/IG_UI.json 缺失",
       lambda r: os.remove(os.path.join(r, TR, "CH", "IG_UI.json")))

def new_cn_key(r):
    path = os.path.join(r, TR, "CN", "IG_UI.json")
    with open(path, encoding="utf-8") as handle:
        data = json.load(handle)
    data["IGUI_MZT_NEW"] = "新"
    write_json(r, "CN", "IG_UI.json", data)
mutate("i18n: a new CN own key must reach CH and EN", ("i18n",), "IGUI_MZT_NEW", new_cn_key)

# exempt and foreign keys: PTCG may be CN/CH only, other mods' keys are not our business
root = tempfile.mkdtemp(prefix="mzt-verify-")
try:
    good_tree(root)
    cn_path = os.path.join(root, TR, "CN", "IG_UI.json")
    with open(cn_path, encoding="utf-8") as handle:
        data = json.load(handle)
    data["IGUI_PTCG_MZT_OnlyChinese"] = "只在中文"
    data["IGUI_SomeoneElse_X"] = "别人的"
    write_json(root, "CN", "IG_UI.json", data)
    expect("i18n: PTCG-prefixed and foreign keys are exempt", root, ("i18n",), 0)
finally:
    shutil.rmtree(root, ignore_errors=True)

# 4. one time-scale factor
mutate("timescale: nutrition scale differs", ("timescale",), "tsc.nutritionScale=0.05",
       lambda r: edit(r, "server/manifest.json", '"tsc.nutritionScale": "0.2"', '"tsc.nutritionScale": "0.05"'))
mutate("timescale: food rot constant differs", ("timescale",), "FoodRotAgent 腐烂常量",
       lambda r: edit(r, "patches/food-rot/FoodRotAgent.java", "0xa3", "0x88"))
mutate("timescale: SLOW changed without the agents", ("timescale",), "应为 1/SLOW",
       lambda r: edit(r, os.path.join(LUA, "shared", "MZTTimeScale.lua"), "SLOW = 5", "SLOW = 6"))
mutate("timescale: a second copy of the factor", ("timescale",), "还有自己的缩放常量",
       lambda r: write(r, os.path.join(LUA, "server", "Dup.lua"), "local SLOW = 5\n"))

# the real repository passes
repo = os.path.abspath(os.path.join(HERE, ".."))
expect("repository passes all checks", repo, (), 0)

if failures:
    print("verify_checks tests FAILED: %d" % len(failures))
    sys.exit(1)
print("verify_checks tests passed")