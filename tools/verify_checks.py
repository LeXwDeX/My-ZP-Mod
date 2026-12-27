#!/usr/bin/env python3
"""verify.sh 的补充断言（只用标准库）。

用法：verify_checks.py [仓库根目录] [--check version|cjk|i18n|glossary|timescale ...]   默认检查全部
输出：每条断言一行 "OK  ..."，每个问题一行 "FAIL  ..."；有任何 FAIL 时退出码 1。

  version  mod.info 的 modversion == CHANGELOG.md 第一条版本号 == MZTCombatTuning.VERSION
           （验收日志 "server tuning active (<版本>)" 打印的就是后者）
  cjk      MOD 目录里的 Lua：含中文（U+4E00..U+9FFF）的字符串字面量只允许出现在
           tools/cjk-literal-allowlist.txt 列出的文件；名单里已不含中文字面量的文件报“白名单过期”
  timescale  统一缩放因子：MZTTimeScale.SLOW 与 server/manifest.json 的 tsc.nutritionScale / tsc.calorieScale
           （= 1/SLOW）和 patches/food-rot 的腐烂常量（= 0.4/SLOW）一致；MOD 里除 MZTTimeScale.lua 外不得再写缩放常量
  i18n     CN 翻译里 MZT / MyZombieTweaks / VHSQueue 自有键：CH、EN 必须都有，且 EN 的值不含中文
  glossary TRANSLATION_GLOSSARY.md “不要用”的词不得出现在 CN 翻译里（“待改的旧文字”列出的键除外，改掉后要删行）
"""
import glob
import json
import os
import re
import sys

CJK = re.compile("[\u4e00-\u9fff]")
OWN_KEY = re.compile(r"MZT|MyZombieTweaks|VHSQueue")
# PTCG（Pokemon Trading Cards Game）汉化键按设计只在 CN/CH，不要求 EN；显式列出，不靠“碰巧通过”
EXEMPT_KEY_PREFIXES = ("IGUI_PTCG_", "ContextMenu_PTCG_", "Sandbox_PTCG_", "Tooltip_PTCG_", "PTCG_")
EXEMPT_LANGS = {"EN"}

MOD_REL = os.path.join("mods", "MyZombieTweaks")
LUA_REL = os.path.join(MOD_REL, "common", "media", "lua")
TRANSLATE_REL = os.path.join(LUA_REL, "shared", "Translate")
GLOSSARY_REL = "TRANSLATION_GLOSSARY.md"
ALLOWLIST_REL = os.path.join("tools", "cjk-literal-allowlist.txt")

problems = []


def ok(message):
    print("OK    " + message)


def fail(message):
    problems.append(message)
    print("FAIL  " + message)


def read_text(path):
    with open(path, "rb") as handle:
        return handle.read().decode("utf-8", errors="replace")


# ---------------------------------------------------------------- version
def check_version(root):
    info = os.path.join(root, MOD_REL, "common", "mod.info")
    changelog = os.path.join(root, "CHANGELOG.md")
    tuning = os.path.join(root, LUA_REL, "shared", "MZTCombatTuning.lua")
    versions = {}
    try:
        match = re.search(r"^modversion=(\S+)", read_text(info), re.M)
        versions["mod.info modversion"] = match.group(1) if match else None
    except OSError as error:
        versions["mod.info modversion"] = None
        fail("读不到 mod.info：%s" % error)
    try:
        match = re.search(r"^##\s+(\d+(?:\.\d+)+)", read_text(changelog), re.M)
        versions["CHANGELOG 首条"] = match.group(1) if match else None
    except OSError as error:
        versions["CHANGELOG 首条"] = None
        fail("读不到 CHANGELOG.md：%s" % error)
    try:
        match = re.search(r'^MZTCombatTuning\.VERSION\s*=\s*"([^"]+)"', read_text(tuning), re.M)
        versions["MZTCombatTuning.VERSION"] = match.group(1) if match else None
    except OSError as error:
        versions["MZTCombatTuning.VERSION"] = None
        fail("读不到 MZTCombatTuning.lua：%s" % error)
    missing = [name for name, value in versions.items() if value is None]
    for name in missing:
        fail("取不到版本号：%s" % name)
    if missing:
        return
    if len(set(versions.values())) == 1:
        ok("版本一致：mod.info = CHANGELOG 首条 = MZTCombatTuning.VERSION = %s" % next(iter(versions.values())))
    else:
        fail("版本不一致：" + "，".join("%s=%s" % item for item in versions.items()))


# ---------------------------------------------------------------- cjk literals
_LONG_OPEN = re.compile(r"\[(=*)\[")


def lua_string_literals(source):
    """Yield (line, text) for every string literal that is not inside a comment.

    Handles --, --[[ ]], --[=[ ]=] comments and "...", '...', [[...]], [=[...]=] strings. Decimal escapes (\\228)
    are decoded as bytes so an escaped CJK literal is found too."""
    i, n, line = 0, len(source), 1
    while i < n:
        c = source[i]
        if c == "\n":
            line += 1
            i += 1
            continue
        if source.startswith("--", i):
            opened = _LONG_OPEN.match(source, i + 2)
            if opened:
                close = "]" + opened.group(1) + "]"
                end = source.find(close, opened.end())
                end = n if end < 0 else end + len(close)
                line += source.count("\n", i, end)
                i = end
            else:
                end = source.find("\n", i)
                i = n if end < 0 else end
            continue
        if c in "\"'":
            start_line = line
            j = i + 1
            data = bytearray()
            while j < n and source[j] != c and source[j] != "\n":
                if source[j] == "\\" and j + 1 < n:
                    nxt = source[j + 1]
                    digits = re.match(r"\d{1,3}", source[j + 1:j + 4])
                    if digits:
                        data.append(int(digits.group(0)) & 255)
                        j += 1 + len(digits.group(0))
                        continue
                    if nxt == "\n":
                        line += 1
                    data.extend(nxt.encode("utf-8"))
                    j += 2
                    continue
                data.extend(source[j].encode("utf-8"))
                j += 1
            yield start_line, data.decode("utf-8", errors="replace")
            i = j + 1 if j < n and source[j] == c else j
            continue
        opened = _LONG_OPEN.match(source, i) if c == "[" else None
        if opened:
            close = "]" + opened.group(1) + "]"
            end = source.find(close, opened.end())
            body_end = n if end < 0 else end
            yield line, source[opened.end():body_end]
            end = n if end < 0 else end + len(close)
            line += source.count("\n", i, end)
            i = end
            continue
        i += 1


def raw_literals(root):
    """[(relative path, line)] of string literals with a character typed directly instead of as \\ddd bytes.

    The game's Lua compiler keeps only the low byte of such a character, so the text is garbage on screen."""
    found = []
    for folder, _dirs, files in os.walk(os.path.join(root, MOD_REL)):
        for name in sorted(files):
            if not name.endswith(".lua"):
                continue
            path = os.path.join(folder, name)
            # same scan, with the characters in question marked by a byte no escape in the MOD uses
            source = re.sub("[^\x00-\x7f]", "\x7f", read_text(path))
            for line, text in lua_string_literals(source):
                if "\x7f" in text:
                    found.append((os.path.relpath(path, root).replace(os.sep, "/"), line))
    return found


def cjk_literal_files(root):
    """{relative path: first line with a CJK string literal} for every Lua file under the MOD directory."""
    found = {}
    base = os.path.join(root, MOD_REL)
    for folder, _dirs, files in os.walk(base):
        for name in sorted(files):
            if not name.endswith(".lua"):
                continue
            path = os.path.join(folder, name)
            for line, text in lua_string_literals(read_text(path)):
                if CJK.search(text):
                    found[os.path.relpath(path, root).replace(os.sep, "/")] = line
                    break
    return found


def read_allowlist(root):
    path = os.path.join(root, ALLOWLIST_REL)
    entries = []
    try:
        text = read_text(path)
    except OSError as error:
        fail("读不到白名单 %s：%s" % (ALLOWLIST_REL.replace(os.sep, "/"), error))
        return None
    for raw in text.splitlines():
        entry = raw.split("#", 1)[0].strip()
        if entry:
            entries.append(entry.replace("\\", "/"))
    return entries


def check_cjk(root):
    allow = read_allowlist(root)
    if allow is None:
        return
    found = cjk_literal_files(root)
    bad = 0
    for rel, line in sorted(found.items()):
        if rel not in allow:
            bad += 1
            fail("中文字面量不在白名单：%s:%d（中文应放 Translate/*/*.json，用 getText；确需保留就加进 %s 并写理由）"
                 % (rel, line, ALLOWLIST_REL.replace(os.sep, "/")))
    for rel in allow:
        if rel not in found:
            bad += 1
            if os.path.exists(os.path.join(root, rel)):
                fail("白名单过期：%s 已不含中文字符串字面量，请从白名单删除" % rel)
            else:
                fail("白名单过期：%s 不存在，请从白名单删除" % rel)
    for rel, line in raw_literals(root):
        bad += 1
        fail("字符串里直接写了非英文字符：%s:%d（游戏的 Lua 引擎只保留低字节，会显示成乱码；用 getText，白名单文件里写成 \\ddd 字节）"
             % (rel, line))
    if not bad:
        ok("中文字面量白名单：%d 个文件含中文字符串字面量，全部在白名单（%d 项）" % (len(found), len(allow)))


# ---------------------------------------------------------------- own keys in three languages
def load_json(path):
    try:
        with open(path, encoding="utf-8") as handle:
            data = json.load(handle)
        return data if isinstance(data, dict) else None
    except (OSError, ValueError):
        return None


def check_i18n(root):
    base = os.path.join(root, TRANSLATE_REL)
    cn_files = sorted(glob.glob(os.path.join(base, "CN", "*.json")))
    if not cn_files:
        fail("找不到 CN 翻译：%s" % TRANSLATE_REL.replace(os.sep, "/"))
        return
    total, bad = 0, 0
    for cn_path in cn_files:
        name = os.path.basename(cn_path)
        cn = load_json(cn_path)
        if cn is None:
            bad += 1
            fail("CN/%s 不是合法 JSON 对象" % name)
            continue
        own = [k for k in cn if OWN_KEY.search(k) and not k.startswith(EXEMPT_KEY_PREFIXES)]
        total += len(own)
        for lang in ("CH", "EN"):
            if not own:
                continue
            other = load_json(os.path.join(base, lang, name))
            if other is None:
                bad += 1
                fail("%s/%s 缺失或不是合法 JSON，CN 有 %d 个自有键" % (lang, name, len(own)))
                continue
            missing = [k for k in own if k not in other]
            if missing:
                bad += 1
                fail("%s/%s 缺 %d 个自有键：%s%s" % (lang, name, len(missing), ", ".join(missing[:8]),
                                                    " ..." if len(missing) > 8 else ""))
            if lang == "EN":
                cjk = [k for k in own if k in other and isinstance(other[k], str) and CJK.search(other[k])]
                if cjk:
                    bad += 1
                    fail("EN/%s 有 %d 个自有键的值含中文：%s" % (name, len(cjk), ", ".join(cjk[:8])))
    if not bad:
        ok("自有键三语齐全：CN %d 个自有键（MZT/MyZombieTweaks/VHSQueue，%d 个文件）CH、EN 都有，EN 无中文；PTCG 前缀豁免 EN"
           % (total, len(cn_files)))


# ---------------------------------------------------------------- glossary
def check_glossary(root):
    try:
        text = read_text(os.path.join(root, GLOSSARY_REL))
    except OSError as error:
        fail("读不到 %s：%s" % (GLOSSARY_REL, error))
        return
    table, _, old = text.partition("## 待改的旧文字")
    avoid = {}
    for line in table.splitlines():
        cells = [c.strip() for c in line.strip().strip("|").split("|")] if line.startswith("|") else []
        if len(cells) >= 3 and cells[1] != "中文" and not set(cells[1]) <= {"-"}:
            avoid.update((word, cells[1]) for word in cells[2].split("、") if word)
    listed = set(re.findall(r"^- `([^`]+)`", old, re.M))
    if not avoid:
        fail("%s 里没有解析到“不要用”的词" % GLOSSARY_REL)
        return
    bad, seen = 0, set()
    for path in sorted(glob.glob(os.path.join(root, TRANSLATE_REL, "CN", "*.json"))):
        for key, value in (load_json(path) or {}).items():
            words = [w for w in avoid if isinstance(value, str) and w in value]
            if words and key in listed:
                seen.add(key)
            elif words:
                bad += 1
                fail("用词不合词典：CN/%s %s 写了“%s”，应为“%s”" % (os.path.basename(path), key, words[0], avoid[words[0]]))
    for key in sorted(listed - seen):
        bad += 1
        fail("%s 的“待改的旧文字”已过期，请删除：%s" % (GLOSSARY_REL, key))
    if not bad:
        ok("翻译词典：%d 个禁用写法没有新出现，待改旧文字 %d 条" % (len(avoid), len(listed)))

# ------------------------------------------------------------- timescale
def float32_bytes(value):
    import struct
    return struct.pack(">f", value)


def check_timescale(root):
    shared = os.path.join(root, LUA_REL, "shared", "MZTTimeScale.lua")
    try:
        match = re.search(r"^MZTTimeScale\.SLOW\s*=\s*([0-9.]+)\s*$", read_text(shared), re.M)
    except OSError as error:
        fail("读不到 MZTTimeScale.lua：%s" % error)
        return
    if not match or float(match.group(1)) <= 0:
        fail("MZTTimeScale.lua 里找不到有效的 MZTTimeScale.SLOW = <数字>")
        return
    slow = float(match.group(1))
    factor = 1.0 / slow
    good = True
    manifest = os.path.join(root, "server", "manifest.json")
    try:
        props = load_json(manifest).get("system_properties", {})
    except (OSError, ValueError, AttributeError) as error:
        fail("读不到 server/manifest.json：%s" % error)
        return
    for key in ("tsc.nutritionScale", "tsc.calorieScale"):
        try:
            value = float(props.get(key))
        except (TypeError, ValueError):
            fail("manifest system_properties 缺 %s" % key)
            good = False
            continue
        if abs(value - factor) > 1e-9:
            fail("%s=%s，应为 1/SLOW=%g" % (key, props.get(key), factor))
            good = False
    agent = os.path.join(root, "patches", "food-rot", "FoodRotAgent.java")
    try:
        source = read_text(agent)
    except OSError as error:
        fail("读不到 FoodRotAgent.java：%s" % error)
        return
    block = re.search(r"NEW_[A-Z0-9_]+\s*=\s*\{([^}]*)\}", source)
    if not block:
        fail("FoodRotAgent.java 里找不到 NEW_* 字节常量")
        return
    got = bytes(int(x, 16) for x in re.findall(r"0x([0-9a-fA-F]{2})", block.group(1)))
    if got != float32_bytes(0.4 * factor):
        fail("FoodRotAgent 腐烂常量 %s，应为 0.4/SLOW 的 float32 %s" % (got.hex(), float32_bytes(0.4 * factor).hex()))
        good = False
    lua_root = os.path.join(root, LUA_REL)
    for path in glob.glob(os.path.join(lua_root, "**", "*.lua"), recursive=True):
        if os.path.basename(path) == "MZTTimeScale.lua":
            continue
        text = read_text(path)
        if re.search(r"\bSLOW\s*=", text) or "ReferenceDayMinutes" in text or "GlobalScalePercent" in text:
            fail("%s 里还有自己的缩放常量，应只用 MZTTimeScale" % os.path.relpath(path, root))
            good = False
    if good:
        ok("缩放因子统一：SLOW=%g，tsc.*=%g，食物腐烂=%g" % (slow, factor, 0.4 * factor))


CHECKS = {"version": check_version, "cjk": check_cjk, "i18n": check_i18n, "glossary": check_glossary, "timescale": check_timescale}


def main(argv):
    root = None
    names = []
    args = list(argv)
    while args:
        arg = args.pop(0)
        if arg == "--check" and args:
            names.append(args.pop(0))
        elif root is None:
            root = arg
        else:
            print("未知参数：%s" % arg)
            return 2
    root = os.path.abspath(root or os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
    names = names or list(CHECKS)
    for name in names:
        if name not in CHECKS:
            print("未知检查：%s（可选 %s）" % (name, ", ".join(CHECKS)))
            return 2
    for name in names:
        CHECKS[name](root)
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))