#!/usr/bin/env bash
# 打包客户端发布包（结构固定：mods/MyZombieTweaks/** + MyZombieTweaks_jar/MyZombieTweaks.jar）
# 用法：package.sh [仓库根目录] [--label <后缀>]
#   默认输出 <仓库>/dist/MyZombieTweaks-<版本>.zip
#   --label sim 输出 <仓库>/dist/MyZombieTweaks-<版本>-sim.zip（非发布演练，禁止写入 NAS/发布包）
set -euo pipefail

ROOT=""
LABEL=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --label) LABEL="${2:?--label 需要后缀}"; shift 2 ;;
    -*) echo "unknown option: $1" >&2; exit 2 ;;
    *) ROOT="$1"; shift ;;
  esac
done
ROOT="${ROOT:-/DATA/Coding/My-ZP-Mod}"
[[ -z "$LABEL" || "$LABEL" =~ ^[A-Za-z0-9._-]+$ ]] || { echo "label 只允许字母、数字、点、下划线、连字符：$LABEL" >&2; exit 2; }

MOD="$ROOT/mods/MyZombieTweaks"
JAR="$ROOT/patches/myzombietweaks-agent/MyZombieTweaks.jar"
VER=$(grep -m1 '^modversion=' "$MOD/common/mod.info" | cut -d= -f2-)
[ -n "$VER" ] || { echo "读不到 modversion"; exit 2; }

OUT="$ROOT/dist"
SUFFIX=""
if [ -n "$LABEL" ]; then SUFFIX="-$LABEL"; fi
ZIP="$OUT/MyZombieTweaks-$VER$SUFFIX.zip"
mkdir -p "$OUT"
rm -f "$ZIP"

STAGE=$(mktemp -d)
trap 'rm -rf "$STAGE"' EXIT
mkdir -p "$STAGE/mods" "$STAGE/MyZombieTweaks_jar"
cp -a "$MOD" "$STAGE/mods/MyZombieTweaks"
cp -a "$JAR" "$STAGE/MyZombieTweaks_jar/MyZombieTweaks.jar"
# 私有整合内容（他人作品，仅本服务器自用）不进公开仓库，打包时合入
VENDOR="${VENDOR:-/DATA/Coding/MyZombieShop/mods/ZamazonTradingB42}"
[ -d "$VENDOR" ] || { echo "缺少私有整合内容：$VENDOR" >&2; exit 2; }
python3 "$ROOT/tools/vendor_overlay.py" "$VENDOR" "$STAGE/mods/MyZombieTweaks"
VENDOR_TILES="${VENDOR_TILES:-/DATA/Coding/MyZombieTownMaps/mods/TilePacks}"
[ -d "$VENDOR_TILES" ] || { echo "缺少私有整合内容：$VENDOR_TILES" >&2; exit 2; }
python3 "$ROOT/tools/vendor_overlay.py" "$VENDOR_TILES" "$STAGE/mods/MyZombieTweaks"
find "$STAGE" -type f -exec touch -d '2026-01-01 00:00:00' {} +

( cd "$STAGE" && zip -qr9D "$ZIP" mods MyZombieTweaks_jar )

echo "包：$ZIP"
if [ -n "$LABEL" ]; then echo "非发布标签：$LABEL（禁止写入 NAS、发布包或正式服）"; fi
echo "字节：$(stat -c%s "$ZIP")"
echo "SHA-256：$(sha256sum "$ZIP" | cut -d' ' -f1)"
echo "文件数：$(unzip -l "$ZIP" | tail -1 | awk '{print $2}')"
echo "版本回读：$(unzip -p "$ZIP" mods/MyZombieTweaks/common/mod.info | grep -m1 '^modversion=')"
JT=$(mktemp); unzip -qo "$ZIP" MyZombieTweaks_jar/MyZombieTweaks.jar -d "$(dirname "$JT")"; rm -f "$JT"
JARX=$(mktemp -d); unzip -qo "$STAGE/MyZombieTweaks_jar/MyZombieTweaks.jar" -d "$JARX" 2>/dev/null || true
echo "jar 版本：$(unzip -p "$STAGE/MyZombieTweaks_jar/MyZombieTweaks.jar" META-INF/MANIFEST.MF 2>/dev/null | tr -d '\r' | awk -F': ' '/Implementation-Version/{print $2}')"
rm -rf "$JARX"