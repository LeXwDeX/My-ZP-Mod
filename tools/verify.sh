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
  if "$JDK/bin/javac" --release 24 -implicit:none -sourcepath "$AGENT_SRC/stairtest/stub" -d "$tmp" "$AGENT_SRC/MyZombieTweaksRuntime.java" "$AGENT_SRC/MyZombieTweaksAgent.java" "$AGENT_SRC/StairView.java" 2>"$tmp/err"; then
    ref=$(mktemp -d); unzip -qo "$AGENT_SRC/MyZombieTweaks.jar" -d "$ref"
    d=0
    while IFS= read -r c; do
      rel="${c#$tmp/}"
      cmp -s "$c" "$ref/$rel" || { d=$((d+1)); say "class 与仓库 jar 不同：$rel"; }
    done < <(find "$tmp" -name '*.class')
    [ "$d" -eq 0 ] && say "Java agent：源码重编与仓库 jar 的 class 一致" || bad "Java agent 源码与 jar 不同步（$d 个 class）"
    cmp -s "$AGENT_SRC/StairView.java" "$ref/META-INF/licenses/StairView.java" && diff -rq -x StairView.java "$AGENT_SRC/licenses" "$ref/META-INF/licenses" >/dev/null \
      || bad "jar 里缺 StairView 的许可证或源码（LGPL），用 tools/build-jar.sh --write 重编"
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

# 5a-1. Java agent 行为测试：空中载具补丁（桩类 + 真 transformer；在服务端再对真实 BaseVehicle 转换并校验）
AV="$AGENT_SRC/airbornetest"
if [ -x "$JDK/bin/javac" ] && [ -d "$AV" ]; then
  av=$(mktemp -d); av_real=()
  if sudo -n cat "${PZ_PROD_ROOT:-/DATA/AppData/ProjectZomboid}/server/java/projectzomboid.jar" >"$av/pz.jar" 2>/dev/null; then
    av_real=("$av/pz.jar")
  elif [ "$(hostname)" = "cat-server" ]; then
    bad "在服务端却读不到游戏 jar，空中载具补丁没有对真实 BaseVehicle 校验"
  fi
  if "$JDK/bin/javac" --release 24 -d "$av/agent" "$AGENT_SRC/MyZombieTweaksRuntime.java" "$AGENT_SRC/MyZombieTweaksAgent.java" 2>"$av/err" \
     && find "$AV/stub" -name '*.java' -print0 | xargs -0 "$JDK/bin/javac" --release 24 -d "$av/stub" 2>>"$av/err" \
     && "$JDK/bin/javac" --release 24 -cp "$av/agent" -d "$av/test" "$AV/TestAirborneVehicle.java" 2>>"$av/err"; then
    if avout=$("$JDK/bin/java" -Xverify:all -cp "$av/agent:$av/test" TestAirborneVehicle "$av/stub" "${av_real[@]}" 2>&1); then
      say "Java agent：空中载具补丁行为测试通过（真实 BaseVehicle：$([ ${#av_real[@]} -gt 0 ] && echo 已校验 || echo 跳过)）"
    else
      bad "空中载具补丁行为测试失败：$(printf '%s' "$avout" | grep -m1 -E 'AssertionError|Exception')"
    fi
  else
    bad "空中载具补丁测试编译失败：$(tail -3 "$av/err")"
  fi
  rm -rf "$av"
fi

# 5a-1b. Java agent 行为测试：近战缺骨骼防护（桩类 + 真 transformer；在服务端再对真实 CombatManager 转换并校验）
BT="$AGENT_SRC/bonetest"
if [ -x "$JDK/bin/javac" ] && [ -d "$BT" ]; then
  bt=$(mktemp -d); bt_real=()
  if sudo -n cat "${PZ_PROD_ROOT:-/DATA/AppData/ProjectZomboid}/server/java/projectzomboid.jar" >"$bt/pz.jar" 2>/dev/null; then
    bt_real=("$bt/pz.jar")
  elif [ "$(hostname)" = "cat-server" ]; then
    bad "在服务端却读不到游戏 jar，缺骨骼防护没有对真实 CombatManager 校验"
  fi
  if "$JDK/bin/javac" --release 24 -d "$bt/agent" "$AGENT_SRC/MyZombieTweaksRuntime.java" "$AGENT_SRC/MyZombieTweaksAgent.java" 2>"$bt/err" \
     && find "$BT/stub" -name '*.java' -print0 | xargs -0 "$JDK/bin/javac" --release 24 -d "$bt/stub" 2>>"$bt/err" \
     && "$JDK/bin/javac" --release 24 -cp "$bt/agent" -d "$bt/test" "$BT/TestMissingBone.java" 2>>"$bt/err"; then
    if btout=$("$JDK/bin/java" -Xverify:all -cp "$bt/agent:$bt/test" TestMissingBone "$bt/stub" "${bt_real[@]}" 2>&1); then
      say "Java agent：近战缺骨骼防护行为测试通过（真实 CombatManager：$([ ${#bt_real[@]} -gt 0 ] && echo 已校验 || echo 跳过)）"
    else
      bad "近战缺骨骼防护行为测试失败：$(printf '%s' "$btout" | grep -m1 -E 'AssertionError|Exception')"
    fi
  else
    bad "近战缺骨骼防护测试编译失败：$(tail -3 "$bt/err")"
  fi
  rm -rf "$bt"
fi

# 5a-1c. Java agent 行为测试：生化危机 BOSS 强化（桩类 + 真 transformer；在服务端再对工坊里真实的 REZed 转换并校验）
BO="$AGENT_SRC/bosstest"
if [ -x "$JDK/bin/javac" ] && [ -d "$BO" ]; then
  bo=$(mktemp -d); bo_real=()
  bo_p="${PZ_PROD_ROOT:-/DATA/AppData/ProjectZomboid}/server"
  bo_jar=$(sudo -n find "$bo_p/steamapps/workshop/content/108600/3860548217" -name ResidentEvilBOWs.jar 2>/dev/null | sort -V | tail -1)
  if [ -n "$bo_jar" ] && sudo -n cat "$bo_p/java/projectzomboid.jar" >"$bo/pz.jar" 2>/dev/null && sudo -n cat "$bo_jar" >"$bo/re.jar" 2>/dev/null; then
    bo_real=("$bo/pz.jar" "$bo/re.jar")
  elif [ "$(hostname)" = "cat-server" ]; then
    bad "在服务端却读不到游戏 jar 或 ResidentEvilBOWs.jar，BOSS 强化没有对真实 REZed 校验"
  fi
  if "$JDK/bin/javac" --release 24 -d "$bo/agent" "$AGENT_SRC/MyZombieTweaksRuntime.java" "$AGENT_SRC/MyZombieTweaksAgent.java" 2>"$bo/err" \
     && find "$BO/stub" -name '*.java' -print0 | xargs -0 "$JDK/bin/javac" --release 24 -d "$bo/stub" 2>>"$bo/err" \
     && "$JDK/bin/javac" --release 24 -cp "$bo/agent" -d "$bo/test" "$BO/TestBossToughness.java" 2>>"$bo/err"; then
    if boout=$("$JDK/bin/java" -Xverify:all -cp "$bo/agent:$bo/test" TestBossToughness "$bo/stub" "${bo_real[@]}" 2>&1); then
      say "Java agent：生化危机 BOSS 强化行为测试通过（真实 REZed：$([ ${#bo_real[@]} -gt 0 ] && echo 已校验 || echo 跳过)）"
    else
      bad "生化危机 BOSS 强化行为测试失败：$(printf '%s' "$boout" | grep -m1 -E 'AssertionError|Exception')"
    fi
  else
    bad "生化危机 BOSS 强化测试编译失败：$(tail -3 "$bo/err")"
  fi
  rm -rf "$bo"
fi

# 5a-1d. Java agent 行为测试：市电覆盖全地图（桩类 + 真 transformer；能读到游戏 jar 时再校验真实 IsoGridSquare）
PW="$AGENT_SRC/powertest"
if [ -x "$JDK/bin/javac" ] && [ -d "$PW" ]; then
  pw=$(mktemp -d); pw_real=()
  if sudo -n cat "${PZ_PROD_ROOT:-/DATA/AppData/ProjectZomboid}/server/java/projectzomboid.jar" >"$pw/pz.jar" 2>/dev/null; then
    pw_real=("$pw/pz.jar")
  elif [ "$(hostname)" = "cat-server" ]; then
    bad "在服务端却读不到游戏 jar，市电补丁没有对真实 IsoGridSquare 校验"
  fi
  if "$JDK/bin/javac" --release 24 -d "$pw/agent" "$AGENT_SRC/MyZombieTweaksRuntime.java" "$AGENT_SRC/MyZombieTweaksAgent.java" 2>"$pw/err" \
     && find "$PW/stub" -name '*.java' -print0 | xargs -0 "$JDK/bin/javac" --release 24 -d "$pw/stub" 2>>"$pw/err" \
     && "$JDK/bin/javac" --release 24 -cp "$pw/agent" -d "$pw/test" "$PW/TestMainsEverywhere.java" 2>>"$pw/err"; then
    if pwout=$("$JDK/bin/java" -Xverify:all -cp "$pw/agent:$pw/test:$pw/stub" TestMainsEverywhere "$pw/stub" "${pw_real[@]}" 2>&1); then
      say "Java agent：市电覆盖全地图行为测试通过（真实 IsoGridSquare：$([ ${#pw_real[@]} -gt 0 ] && echo 已校验 || echo 跳过)）"
    else
      bad "市电覆盖全地图行为测试失败：$(printf '%s' "$pwout" | grep -m1 -E 'AssertionError|Exception')"
    fi
  else
    bad "市电覆盖全地图测试编译失败：$(tail -3 "$pw/err")"
  fi
  rm -rf "$pw"
fi

# 5a-1d2. Java agent 行为测试：安瑞斯军营的房间对回存档里的房子（桩类；在服务端再校验真实类，并核对当前工坊地图的 24 个房间）
RT="$AGENT_SRC/roomtest"
if [ -x "$JDK/bin/javac" ] && [ -d "$RT" ]; then
  rt=$(mktemp -d); rt_real=()
  rt_p="${PZ_PROD_ROOT:-/DATA/AppData/ProjectZomboid}/server"
  if sudo -n cat "$rt_p/java/projectzomboid.jar" >"$rt/pz.jar" 2>/dev/null \
     && sudo -n cat "$rt_p/steamapps/workshop/content/108600/3659676359/mods/AnruisiTown/common/media/maps/AnruisiTown/48_45.lotheader" >"$rt/map" 2>/dev/null; then
    rt_real=("$rt/pz.jar" "$rt/map")
  elif [ "$(hostname)" = "cat-server" ]; then
    bad "在服务端却读不到游戏 jar 或安瑞斯地图，军营房间没有对真实文件核对"
  fi
  if "$JDK/bin/javac" --release 24 -d "$rt/agent" "$AGENT_SRC/MyZombieTweaksRuntime.java" "$AGENT_SRC/MyZombieTweaksAgent.java" 2>"$rt/err" \
     && find "$RT/stub" -name '*.java' -print0 | xargs -0 "$JDK/bin/javac" --release 24 -d "$rt/stub" 2>>"$rt/err" \
     && "$JDK/bin/javac" --release 24 -cp "$rt/agent:$rt/stub" -d "$rt/test" "$RT/TestBaseRooms.java" 2>>"$rt/err"; then
    if rtout=$("$JDK/bin/java" -Xverify:all -cp "$rt/agent:$rt/test:$rt/stub" TestBaseRooms "$rt/stub" "${rt_real[@]}" 2>&1); then
      say "Java agent：安瑞斯军营房间测试通过（真实类和当前地图：$([ ${#rt_real[@]} -gt 0 ] && echo 已核对 || echo 跳过)）"
    else
      bad "安瑞斯军营房间测试失败（地图又改了就更新 BASE_ROOMS）：$(printf '%s' "$rtout" | grep -m1 -E 'AssertionError|Exception')"
    fi
  else
    bad "安瑞斯军营房间测试编译失败：$(tail -3 "$rt/err")"
  fi
  rm -rf "$rt"
fi

# 5a-1e. Java agent：保留光剑模组在本机生成的敌人（桩类；能读到游戏 jar 时核对真实方法名）
KZ="$AGENT_SRC/keeptest"
if [ -x "$JDK/bin/javac" ] && [ -d "$KZ" ]; then
  kz=$(mktemp -d); kz_real=()
  sudo -n cat "${PZ_PROD_ROOT:-/DATA/AppData/ProjectZomboid}/server/java/projectzomboid.jar" >"$kz/pz.jar" 2>/dev/null && kz_real=("$kz/pz.jar")
  [ ${#kz_real[@]} -eq 0 ] && [ "$(hostname)" = "cat-server" ] && bad "在服务端却读不到游戏 jar，keepZombie 没有核对真实方法名"
  if find "$KZ/stub" -name '*.java' -print0 | xargs -0 "$JDK/bin/javac" --release 24 -d "$kz/a" "$AGENT_SRC/MyZombieTweaksRuntime.java" "$AGENT_SRC/MyZombieTweaksAgent.java" "$KZ/TestKeepZombie.java" 2>"$kz/err" \
     && kzout=$("$JDK/bin/java" -cp "$kz/a" TestKeepZombie "${kz_real[@]}" 2>&1); then
    say "Java agent：保留本机敌人测试通过（真实方法名：$([ ${#kz_real[@]} -gt 0 ] && echo 已核对 || echo 跳过)）"
  else
    bad "保留本机敌人测试失败：$(tail -3 "$kz/err"; printf '%s' "${kzout:-}" | grep -m1 -E 'AssertionError|Exception')"
  fi
  rm -rf "$kz"
fi

# 5a-1f. Java agent 行为测试：楼梯视野（桩类 + 真 transformer；在服务端再校验真实的 5 个绘制类，并核对 StairView 用到的游戏成员都在）
#   PZOPT_OVERRIDES=<pzopt/overrides 目录> 时另对 PZ Optimization 的覆盖类校验（客户端才有，手工传入）
ST="$AGENT_SRC/stairtest"
if [ -x "$JDK/bin/javac" ] && [ -d "$ST" ]; then
  st=$(mktemp -d); st_real=()
  if sudo -n cat "${PZ_PROD_ROOT:-/DATA/AppData/ProjectZomboid}/server/java/projectzomboid.jar" >"$st/pz.jar" 2>/dev/null; then
    st_real=("$st/pz.jar")
    [ -n "${PZOPT_OVERRIDES:-}" ] && st_real+=("$PZOPT_OVERRIDES")
  elif [ "$(hostname)" = "cat-server" ]; then
    bad "在服务端却读不到游戏 jar，楼梯视野没有对真实类校验"
  fi
  if "$JDK/bin/javac" --release 24 -implicit:none -sourcepath "$ST/stub" -d "$st/agent" "$AGENT_SRC/MyZombieTweaksRuntime.java" "$AGENT_SRC/MyZombieTweaksAgent.java" "$AGENT_SRC/StairView.java" 2>"$st/err" \
     && find "$ST/stub" -name '*.java' -print0 | xargs -0 "$JDK/bin/javac" --release 24 -d "$st/stub" 2>>"$st/err" \
     && "$JDK/bin/javac" --release 24 -cp "$st/agent:$st/stub" -d "$st/test" "$ST/TestStairView.java" 2>>"$st/err"; then
    if stout=$("$JDK/bin/java" -Xverify:all -cp "$st/agent:$st/test:$st/stub" TestStairView "$st/stub" "${st_real[@]}" 2>&1); then
      say "Java agent：楼梯视野行为测试通过（真实类：$([ ${#st_real[@]} -gt 0 ] && echo 已校验 || echo 跳过)，PZ Optimization 覆盖类：$([ ${#st_real[@]} -gt 1 ] && echo 已校验 || echo 跳过)）"
    else
      bad "楼梯视野行为测试失败：$(printf '%s' "$stout" | grep -m1 -E 'AssertionError|Exception')"
    fi
  else
    bad "楼梯视野测试编译失败：$(tail -3 "$st/err")"
  fi
  rm -rf "$st"
fi

# 5a-2. SnowRampAgent 行为测试（桩类 + 真 transformer；能读到正式服游戏 jar 时再对真实 ClimateManager 转换并校验）
SR="$ROOT/patches/snow-ramp"
if [ -x "$JDK/bin/javac" ] && [ -d "$SR/test" ]; then
  sr=$(mktemp -d); sr_real=()
  if sudo -n cat "${PZ_PROD_ROOT:-/DATA/AppData/ProjectZomboid}/server/java/projectzomboid.jar" >"$sr/pz.jar" 2>/dev/null \
     && unzip -qo "$sr/pz.jar" zombie/iso/weather/ClimateManager.class -d "$sr/real" 2>/dev/null; then
    sr_real=("$sr/real/zombie/iso/weather/ClimateManager.class" "$sr/pz.jar")
  elif [ "$(hostname)" = "cat-server" ]; then
    bad "在服务端却读不到游戏 jar，SnowRampAgent 没有对真实 ClimateManager 校验"
  fi
  mapfile -t sr_stubs < <(find "$SR/test/zombie" -name '*.java')
  if "$JDK/bin/javac" --release 24 -d "$sr/agent" "$SR/SnowRampAgent.java" 2>"$sr/err" \
     && "$JDK/bin/javac" --release 24 -d "$sr/stub" "${sr_stubs[@]}" 2>>"$sr/err" \
     && "$JDK/bin/javac" --release 24 -cp "$sr/agent" -d "$sr/test" "$SR/test/TestSnowRamp.java" 2>>"$sr/err"; then
    if srout=$("$JDK/bin/java" -Xverify:all -cp "$sr/agent:$sr/test" TestSnowRamp "$sr/stub" "${sr_real[@]}" 2>&1); then
      say "Java agent：SnowRampAgent 行为测试通过（真实 ClimateManager：$([ ${#sr_real[@]} -gt 0 ] && echo 已校验 || echo 跳过)）"
    else
      bad "SnowRampAgent 行为测试失败：$(printf '%s' "$srout" | grep -m1 -E 'AssertionError|Exception')"
    fi
  else
    bad "SnowRampAgent 测试编译失败：$(tail -3 "$sr/err")"
  fi
  rm -rf "$sr"
fi

# 5a-2b. PzoBridgeGuardAgent 行为测试（桩类 + 真 transformer；能读到正式服 PZOServerEngine.jar 时再对真实类转换并校验）
BG="$ROOT/patches/pzo-bridge-guard"
if [ -x "$JDK/bin/javac" ] && [ -d "$BG/test" ]; then
  bg=$(mktemp -d); bg_real=()
  if sudo -n cat "${PZ_PROD_ROOT:-/DATA/AppData/ProjectZomboid}/server/PZOServerEngine.jar" >"$bg/pzo.jar" 2>/dev/null; then
    bg_real=("$bg/pzo.jar")
  elif [ "$(hostname)" = "cat-server" ]; then
    bad "在服务端却读不到 PZOServerEngine.jar，PzoBridgeGuardAgent 没有对真实类校验"
  fi
  if "$JDK/bin/javac" --release 24 -d "$bg/agent" "$BG/PzoBridgeGuardAgent.java" 2>"$bg/err" \
     && "$JDK/bin/javac" --release 24 -d "$bg/stub" "$BG"/test/com/pzoptimizer/*.java 2>>"$bg/err" \
     && "$JDK/bin/javac" --release 24 -cp "$bg/agent" -d "$bg/test" "$BG/test/TestPzoBridgeGuard.java" 2>>"$bg/err"; then
    if bgout=$("$JDK/bin/java" -Xverify:all -cp "$bg/agent:$bg/test" TestPzoBridgeGuard "$bg/stub" "${bg_real[@]}" 2>&1); then
      say "Java agent：PzoBridgeGuardAgent 行为测试通过（真实 PZOServerEngine：$([ ${#bg_real[@]} -gt 0 ] && echo 已校验 || echo 跳过)）"
    else
      bad "PzoBridgeGuardAgent 行为测试失败：$(printf '%s' "$bgout" | grep -m1 -E 'AssertionError|Exception')"
    fi
  else
    bad "PzoBridgeGuardAgent 测试编译失败：$(tail -3 "$bg/err")"
  fi
  rm -rf "$bg"
fi

# 5a-3. 推车守卫对真实游戏类（真实 Kahlua、脚本、物品）：方法在 Lua 里是否可用、估算不低于引擎实际写出的字节。
#   约 15 秒，放后台跑，在第 6 段收结果。2026-12-23：getByteData 被引擎 @HiddenFromLua 隐藏，桩测试看不出来。
CG_LOG=$(mktemp); CG_PID=""
if [ "$(hostname)" = "cat-server" ]; then
  bash "$ROOT/tests/cartguard/run.sh" "$MOD/common/media/lua/server/MZTCartLoadGuard.lua" >"$CG_LOG" 2>&1 &
  CG_PID=$!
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

  # 5b-1. 仓库 manifest 必须与正式服一致（2026-12-15 正式服在仓库外升级 PZO / GeneratorWear，仓库 bundle 落后 5 天才发现）
  #   正式服先于仓库改动 → FAIL，先把 jar/manifest 回收入库；仓库领先（新 jar 已提交、尚未部署）时设 MZT_MANIFEST_AHEAD="<理由>" 降为 WARN。
  PROD="${PZ_PROD_ROOT:-/DATA/AppData/ProjectZomboid}"
  pm=$(mktemp); ph=$(mktemp)
  if sudo -n cat "$PROD/deploy/server-manifest.json" >"$pm" 2>/dev/null; then
    rc=0
    python3 - "$ROOT/server/manifest.json" >"$ph.jars" <<'PY' || rc=$?
import json, sys
m = json.load(open(sys.argv[1], encoding="utf-8"))
for a in m["agents"]:
    print("%s\t%s/%s" % (a["jar"], a["location"], a["jar"]))
PY
    [ -s "$ph.jars" ] || rc=1
    while IFS=$'\t' read -r jar rel; do
      printf '%s\t%s\n' "$jar" "$(sudo -n sha256sum "$PROD/$rel" 2>/dev/null | cut -c1-64)"
    done <"$ph.jars" >"$ph"
    diffs=$(python3 - "$ROOT/server/manifest.json" "$pm" "$ph" <<'PY'
import json, sys
repo = json.load(open(sys.argv[1], encoding="utf-8"))
prod = json.load(open(sys.argv[2], encoding="utf-8"))
out = []
for k in sorted(set(repo) | set(prod)):
    if k != "agents" and repo.get(k) != prod.get(k):
        out.append("%s: 仓库 %r / 正式服 %r" % (k, repo.get(k), prod.get(k)))
ra = {a["name"]: a for a in repo["agents"]}
pa = {a["name"]: a for a in prod["agents"]}
for n in sorted(set(ra) | set(pa)):
    if ra.get(n) != pa.get(n):
        keys = sorted(k for k in set(ra.get(n, {})) | set(pa.get(n, {})) if ra.get(n, {}).get(k) != pa.get(n, {}).get(k))
        out.append("agent %s 字段不同：%s" % (n, ",".join(keys) or "缺失"))
for line in open(sys.argv[3], encoding="utf-8"):
    jar, digest = line.rstrip("\n").split("\t")
    want = next(a["sha256"] for a in repo["agents"] if a["jar"] == jar)
    if digest != want:
        out.append("正式服 %s 实际哈希 %s ≠ 仓库 manifest %s" % (jar, (digest or "读不到")[:16], want[:16]))
print("\n".join(out))
PY
) || rc=$?
    if [ "$rc" -ne 0 ]; then
      bad "仓库/正式服 manifest 核对脚本出错（rc=$rc，manifest 不是合法 JSON 或缺字段），不能当作一致"
    elif [ -z "$diffs" ]; then
      say "仓库 manifest 与正式服一致（$(wc -l <"$ph") 个 jar 哈希相同）"
    elif [ -n "${MZT_MANIFEST_AHEAD:-}" ]; then
      say "WARN  仓库 manifest 与正式服不同（MZT_MANIFEST_AHEAD=$MZT_MANIFEST_AHEAD）："; sed 's/^/      /' <<<"$diffs"
    else
      bad "仓库 manifest 与正式服不同（正式服改了就先回收入库；仓库领先待部署时设 MZT_MANIFEST_AHEAD=<理由>）："; sed 's/^/      /' <<<"$diffs"
    fi
  elif [ "$(hostname)" = "cat-server" ]; then
    bad "在服务端却读不到正式服 manifest：$PROD/deploy/server-manifest.json（检查 sudo -n 与路径）"
  else
    say "WARN  读不到正式服 manifest（不在服务端 cat-server），跳过仓库/正式服一致性核对"
  fi
  rm -f "$pm" "$ph" "$ph.jars"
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
#   anruisi_bag_room.lua 另用正式服当前装着的工坊文件跑一遍（不入库，只读复制到临时目录）；取不到的部分用同形状的模型。
BR_DIR=$(mktemp -d); br_out=""
br_ws="${PZ_PROD_ROOT:-/DATA/AppData/ProjectZomboid}/server/steamapps/workshop/content/108600"
for spec in 3659676359/MilitaryStorageBackpackCapacity.lua 3659676359/AnruisiChinookTrunk.lua 3815888665/TFC_VoidStorage_Shared.lua 3841311674/ParkedRoom.lua; do
  src=$(sudo -n find "$br_ws/${spec%%/*}" -name "${spec##*/}" 2>/dev/null | sort -V | tail -1)
  if [ -z "$src" ] && sudo -n test -d "$br_ws/${spec%%/*}" 2>/dev/null; then bad "工坊模组 ${spec%%/*} 里没有 ${spec##*/}（作者改了文件？MZTAnruisiBagRoom 要重新核对）"; fi
  if [ -n "$src" ] && sudo -n cat "$src" >"$BR_DIR/.part" 2>/dev/null; then mv "$BR_DIR/.part" "$BR_DIR/${spec##*/}"; fi
done
#   anruisi_flight_ui.lua、anruisi_ceiling.lua 用 AnruisiTown 的 AnruisFlight/*.lua；sableluz_force_panel.lua 用光剑模组的原力面板。
SN_DIR=$(mktemp -d)
for spec in 3659676359/client/AnruisFlight/FirstFlightGuide.lua 3659676359/client/AnruisFlight/HUD.lua 3659676359/client/AnruisFlight/Flight.lua \
            3854623190/client/SableLuz_FuerzaPanel.lua 3854623190/client/SableLuz_FuerzaBarra.lua; do
  src=$(sudo -n find "$br_ws/${spec%%/*}" -path "*/${spec#*/}" 2>/dev/null | sort -V | tail -1)
  if [ -z "$src" ] && sudo -n test -d "$br_ws/${spec%%/*}" 2>/dev/null; then bad "工坊模组 ${spec%%/*} 里没有 ${spec#*/}（作者改了文件？MZTAnruisi* / MZTSableLuzWrap 要重新核对）"; fi
  if [ -n "$src" ] && sudo -n cat "$src" >"$SN_DIR/.part" 2>/dev/null; then mv "$SN_DIR/.part" "$SN_DIR/${spec##*/}"; fi
done
#   ironroads_trains.lua 用铁道模组的共享文件；另核对补丁要接的服务端函数还在。
IR_DIR=$(mktemp -d); ir_ws="$br_ws/3844124759"
if sudo -n test -d "$ir_ws" 2>/dev/null; then
  for name in IR_LanguageData IR_Language IR_Core IR_Curve IR_Rail IR_Cargo IR_Wreck IR_Server IR_WreckRemove IR_WreckUI IR_World; do
    src=$(sudo -n find "$ir_ws" -name "$name.lua" 2>/dev/null | sort -V | tail -1)
    if [ -z "$src" ] || ! sudo -n cat "$src" >"$IR_DIR/$name.lua" 2>/dev/null; then bad "铁道模组 3844124759 里没有 $name.lua（作者改了文件？MZTIronRoadsTrains* 要重新核对）"; rm -f "$IR_DIR/$name.lua"; fi
  done
  for spec in 'IR_Server|function S.removeTrain(player,a)' 'IR_Server|removeTrain=S.removeTrain' 'IR_Server|removeWreck=WreckRemove.selected' 'IR_Server|S.newId=' \
              'IR_Server|function S.crossingActive(t)' 'IR_Server|function S.changed()' 'IR_WreckRemove|function Remove.selected(player, args)' \
              'IR_WreckUI|actions.RemoveWreckDirect=option' 'IR_WreckUI|function UI.menu(player,menu,train,car,actions,vehicle)' 'IR_World|op="removeTrain",trainId='; do
    grep -qF -- "${spec#*|}" "$IR_DIR/${spec%%|*}.lua" 2>/dev/null || bad "铁道模组 ${spec%%|*}.lua 里没有 ${spec#*|}（MZTIronRoadsTrains* 要重新核对）"
  done
fi
tpass=0; tfail=0
for f in "$ROOT"/tests/*.lua; do
  case "$(basename "$f")" in
    world_container_sync.lua) out=$(lua5.1 "$f" "$MOD/common/media/lua" 2>&1) ;;
    anruisi_bag_room.lua) out=$(lua5.1 "$f" "$BR_DIR" 2>&1) ;;   # 分支里 out=$(…) 之后不能再有命令：下面用 $?
    anruisi_flight_ui.lua|anruisi_ceiling.lua|sableluz_force_panel.lua) out=$(lua5.1 "$f" "$SN_DIR" 2>&1) ;;
    ironroads_trains.lua) rm -f "$IR_DIR"/IR_{Server,WreckRemove,WreckUI,World}.lua; out=$(lua5.1 "$f" "$IR_DIR" 2>&1) ;;
    *) out=$(lua5.1 "$f" 2>&1) ;;
  esac
  if [ $? -eq 0 ]; then tpass=$((tpass+1)); else tfail=$((tfail+1)); bad "用例失败：$(basename "$f")  $(printf '%s' "$out" | tail -1)"; fi
  [ "$(basename "$f")" = anruisi_bag_room.lua ] && br_out=$out
done
for f in "$ROOT"/tests/*.py; do
  [ -e "$f" ] || continue
  out=$(python3 "$f" 2>&1)
  if [ $? -eq 0 ]; then tpass=$((tpass+1)); else tfail=$((tfail+1)); bad "用例失败：$(basename "$f")  $(printf '%s' "$out" | grep -m1 '^FAIL' || printf '%s' "$out" | tail -1)"; fi
done
say "测试用例：通过 $tpass / 失败 $tfail"
# 中文换行要用游戏自己的 Lua 引擎再跑一遍：lua5.1 按字节处理字符串，引擎按字符
KL=$(mktemp -d)
if [ -x "$JDK/bin/javac" ] && sudo -n cat "${PZ_PROD_ROOT:-/DATA/AppData/ProjectZomboid}/server/java/projectzomboid.jar" >"$KL/pz.jar" 2>/dev/null \
   && sudo -n cat "${PZ_PROD_ROOT:-/DATA/AppData/ProjectZomboid}/server/stdlib.lua" >"$KL/stdlib.lua" 2>/dev/null; then
  if klout=$("$JDK/bin/javac" -cp "$KL/pz.jar" -d "$KL/o" "$ROOT/tests/kahlua/SableLuzWrapKahlua.java" 2>&1 && cd "$KL" && "$JDK/bin/java" -cp "$KL/pz.jar:$KL/o" SableLuzWrapKahlua "$ROOT" 2>&1) && grep -q '^SABLELUZ_KAHLUA OK' <<<"$klout"; then
    say "光剑中文换行（游戏 Lua 引擎）：$(grep '^SABLELUZ_KAHLUA OK' <<<"$klout")"
  else bad "光剑中文换行（游戏 Lua 引擎）失败：$(tail -2 <<<"$klout")"; fi
  if klout=$("$JDK/bin/javac" -cp "$KL/pz.jar" -d "$KL/o" "$ROOT/tests/kahlua/CnTextsKahlua.java" 2>&1 && cd "$KL" && "$JDK/bin/java" -cp "$KL/pz.jar:$KL/o" CnTextsKahlua "$ROOT" tests/meat_expansion_hunting_cn.lua tests/what_it_does_cn.lua tests/outposts_cn.lua 2>&1) && grep -q '^CNTEXTS_KAHLUA OK' <<<"$klout"; then
    say "写在 Lua 里的中文（游戏 Lua 引擎）：$(grep '^CNTEXTS_KAHLUA OK' <<<"$klout")"
  else bad "写在 Lua 里的中文（游戏 Lua 引擎）失败：$(tail -2 <<<"$klout")"; fi
else say "WARN  取不到游戏 jar 或 JDK，跳过光剑中文换行和写在 Lua 里的中文这两项引擎测试"; fi
rm -rf "$KL"
rm -rf "$BR_DIR" "$SN_DIR" "$IR_DIR"
case "$br_out" in
  *"real AnruisiTown, real Void Storage, real Unified Carts"*) say "AnruisiTown 容量兼容：已用三个真实工坊文件核对" ;;
  *"anruisi_bag_room: OK"*) say "WARN  AnruisiTown 容量兼容：没有全部取到真实工坊文件（$br_out）" ;;
esac
if [ -z "$CG_PID" ]; then
  say "WARN  不在服务端 cat-server，跳过推车守卫的真实游戏类测试"
elif wait "$CG_PID" && grep -q '^CARTGUARD OK' "$CG_LOG"; then
  say "推车守卫（真实游戏类）：$(grep -m1 '^CARTGUARD OK' "$CG_LOG")"
else
  bad "推车守卫真实游戏类测试失败：$(grep -m3 '^CARTGUARD FAIL' "$CG_LOG" | tr '\n' ' ' | grep . || tail -3 "$CG_LOG" | tr '\n' ' ')"
fi
rm -f "$CG_LOG"

say "-----"
if [ "$fail" -eq 0 ]; then say "VERIFY_OK  version=$VER"; else say "VERIFY_FAILED  问题 $fail 项"; fi
exit $([ "$fail" -eq 0 ] && echo 0 || echo 1)