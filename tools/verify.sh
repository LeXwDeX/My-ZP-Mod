#!/usr/bin/env bash
# MyZombieTweaks 本地校验闸门（对应仓库 AGENTS.md「改完 / 交付前」清单）
# 用法：verify.sh [仓库根目录]   默认 /DATA/Coding/My-ZP-Mod
set -uo pipefail

ROOT="${1:-/DATA/Coding/My-ZP-Mod}"
MOD="$ROOT/mods/MyZombieTweaks"
JDK="/opt/jdk25/usr/lib/jvm/java-25-openjdk-amd64"
AGENT_SRC="$ROOT/patches/myzombietweaks-agent"
fail=0

say() { printf '%s\n' "$*"; }
bad() { printf 'FAIL  %s\n' "$*"; fail=$((fail+1)); }

cd "$ROOT" || { say "仓库不存在：$ROOT"; exit 2; }

# 0. 版本 / 工作区
VER=$(grep -m1 '^modversion=' "$MOD/common/mod.info" | cut -d= -f2-)
say "版本：$VER    HEAD：$(git rev-parse --short HEAD)    branch：$(git rev-parse --abbrev-ref HEAD)"
if [ -n "$(git status --porcelain)" ]; then
  say "工作区有未提交改动："; git status --porcelain | head -10
else
  say "工作区干净"
fi
[ "$(git rev-parse HEAD)" = "$(git rev-parse origin/main)" ] && say "与 origin/main 同步" || bad "HEAD 与 origin/main 不一致（先 git pull）"

# 1. Lua 5.1 语法
n=0
while IFS= read -r f; do
  n=$((n+1))
  luac5.1 -p "$f" 2>/dev/null || bad "luac5.1 -p 失败：$f"
done < <(find "$MOD" -name '*.lua' | sort)
say "Lua 语法：$n 个文件"

# 2. Kahlua 缺失的裸全局 next(
bare=$(grep -rnE '(^|[^.[:alnum:]_])next[[:space:]]*\(' --include='*.lua' "$MOD" || true)
[ -z "$bare" ] && say "裸全局 next()：无" || { say "$bare"; bad "发现裸全局 next()（Kahlua 不支持）"; }

# 3. JSON
j=0
while IFS= read -r f; do
  j=$((j+1))
  python3 -m json.tool "$f" >/dev/null || bad "JSON 无效：$f"
done < <(find "$MOD" -name '*.json' | sort)
say "JSON：$j 个文件"

# 4. 空白/冲突标记
git diff --check >/dev/null 2>&1 || bad "git diff --check 报错（行尾空白或冲突标记）"

# 5. Java agent：源码能否用 --release 24 编出与仓库 jar 相同的 class
if [ -x "$JDK/bin/javac" ] && [ -d "$AGENT_SRC" ]; then
  tmp=$(mktemp -d)
  if "$JDK/bin/javac" --release 24 -d "$tmp" "$AGENT_SRC/MyZombieTweaksRuntime.java" "$AGENT_SRC/MyZombieTweaksAgent.java" 2>"$tmp/err"; then
    ref=$(mktemp -d); unzip -qo "$AGENT_SRC/MyZombieTweaks.jar" -d "$ref"
    d=0
    while IFS= read -r c; do
      rel="${c#$tmp/}"
      cmp -s "$c" "$ref/$rel" || { d=$((d+1)); say "class 与仓库 jar 不同：$rel"; }
    done < <(find "$tmp" -name '*.class')
    [ "$d" -eq 0 ] && say "Java agent：源码重编与仓库 jar 的 class 一致" || bad "Java agent 源码与 jar 不同步（$d 个 class）"
    rm -rf "$ref"
  else
    bad "Java agent 编译失败：$(tail -3 "$tmp/err")"
  fi
  rm -rf "$tmp"
  say "jar Implementation-Version：$(unzip -p "$AGENT_SRC/MyZombieTweaks.jar" META-INF/MANIFEST.MF | tr -d '\r' | awk -F': ' '/Implementation-Version/{print $2}')"
else
  bad "缺少 JDK 25（$JDK）或 agent 源码目录"
fi

# 5a. Java agent 行为测试：ServerPlayerDB 补丁（桩类 + 真 transformer，不需要游戏 jar）
P1="$AGENT_SRC/p1test"
if [ -x "$JDK/bin/javac" ] && [ -d "$P1" ]; then
  p1=$(mktemp -d)
  if "$JDK/bin/javac" --release 24 -d "$p1/agent" "$AGENT_SRC/MyZombieTweaksRuntime.java" "$AGENT_SRC/MyZombieTweaksAgent.java" 2>"$p1/err" \
     && "$JDK/bin/javac" --release 24 -d "$p1/stub" "$P1/zombie/savefile/ServerPlayerDB.java" 2>>"$p1/err" \
     && "$JDK/bin/javac" --release 24 -cp "$p1/agent" -d "$p1/test" "$P1/TestServerPlayerDbPatch.java" 2>>"$p1/err"; then
    if p1out=$("$JDK/bin/java" -Xverify:all -cp "$p1/agent:$p1/test" TestServerPlayerDbPatch "$p1/stub" 2>&1); then
      say "Java agent：ServerPlayerDB 补丁行为测试通过"
    else
      bad "ServerPlayerDB 补丁行为测试失败：$(printf '%s' "$p1out" | grep -m1 -E 'AssertionError|Exception' )"
    fi
  else
    bad "ServerPlayerDB 补丁测试编译失败：$(tail -3 "$p1/err")"
  fi
  rm -rf "$p1"
fi

# 5b. 服务端制品（manifest + agent 构建 + 脚本语法）
if [ -f "$ROOT/server/manifest.json" ]; then
  python3 -m json.tool "$ROOT/server/manifest.json" >/dev/null && say "server/manifest.json：有效" || bad "server/manifest.json 不是合法 JSON"
  if bash "$ROOT/server/build.sh" >/tmp/mzt-server-build.log 2>&1; then
    say "服务端 bundle：$(wc -l < "$ROOT/dist/server-bundle/SHA256SUMS") 个文件，哈希核对通过"
  else
    bad "server/build.sh 失败：$(tail -5 /tmp/mzt-server-build.log | tr '\n' ' ')"
  fi
  pybad=0; shbad=0
  while IFS= read -r f; do python3 -c 'import sys; compile(open(sys.argv[1], encoding="utf-8").read(), sys.argv[1], "exec")' "$f" 2>/dev/null || { pybad=$((pybad+1)); bad "Python 语法失败：${f#$ROOT/}"; }; done < <(find "$ROOT/server/scripts" -name '*.py' | sort)
  while IFS= read -r f; do bash -n "$f" 2>/dev/null || { shbad=$((shbad+1)); bad "bash -n 失败：${f#$ROOT/}"; }; done < <(find "$ROOT/server/scripts" -name '*.sh' | sort)
  say "服务端脚本：Python/Bash 语法检查完成"
else
  bad "缺少 server/manifest.json"
fi

# 5c. 版本一致 / Lua 中文字面量白名单 / 自有键三语齐全（tools/verify_checks.py）
if [ -f "$ROOT/tools/verify_checks.py" ]; then
  vc_out=$(python3 "$ROOT/tools/verify_checks.py" "$ROOT" 2>&1); vc_rc=$?
  vc_fail=0
  while IFS= read -r line; do
    case "$line" in
      FAIL\ \ *) vc_fail=$((vc_fail+1)); bad "${line#FAIL  }" ;;
      *) say "$line" ;;
    esac
  done <<< "$vc_out"
  [ "$vc_rc" -ne 0 ] && [ "$vc_fail" -eq 0 ] && bad "verify_checks.py 异常退出（rc=$vc_rc，没有 FAIL 行；看上面的输出）"
else
  bad "缺少 tools/verify_checks.py"
fi

# 6. 测试用例
tpass=0; tfail=0
for f in "$ROOT"/tests/*.lua; do
  case "$(basename "$f")" in
    world_container_sync.lua) out=$(lua5.1 "$f" "$MOD/common/media/lua" 2>&1) ;;
    *) out=$(lua5.1 "$f" 2>&1) ;;
  esac
  if [ $? -eq 0 ]; then tpass=$((tpass+1)); else tfail=$((tfail+1)); bad "用例失败：$(basename "$f")  $(printf '%s' "$out" | tail -1)"; fi
done
for f in "$ROOT"/tests/*.py; do
  [ -e "$f" ] || continue
  out=$(python3 "$f" 2>&1)
  if [ $? -eq 0 ]; then tpass=$((tpass+1)); else tfail=$((tfail+1)); bad "用例失败：$(basename "$f")  $(printf '%s' "$out" | grep -m1 '^FAIL' || printf '%s' "$out" | tail -1)"; fi
done
say "测试用例：通过 $tpass / 失败 $tfail"

say "-----"
if [ "$fail" -eq 0 ]; then say "VERIFY_OK  version=$VER"; else say "VERIFY_FAILED  问题 $fail 项"; fi
exit $([ "$fail" -eq 0 ] && echo 0 || echo 1)