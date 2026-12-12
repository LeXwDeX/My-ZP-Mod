#!/usr/bin/env bash
# 打包客户端发布包（结构固定：mods/MyZombieTweaks/** + MyZombieTweaks_jar/MyZombieTweaks.jar）
# 用法：package.sh [仓库根目录]     输出到 <仓库>/dist/MyZombieTweaks-<版本>.zip
set -euo pipefail

ROOT="${1:-/srv/My-ZP-Mod}"
MOD="$ROOT/mods/MyZombieTweaks"
JAR="$ROOT/patches/myzombietweaks-agent/MyZombieTweaks.jar"
VER=$(grep -m1 '^modversion=' "$MOD/common/mod.info" | cut -d= -f2-)
[ -n "$VER" ] || { echo "读不到 modversion"; exit 2; }

OUT="$ROOT/dist"
ZIP="$OUT/MyZombieTweaks-$VER.zip"
mkdir -p "$OUT"
rm -f "$ZIP"

STAGE=$(mktemp -d)
trap 'rm -rf "$STAGE"' EXIT
mkdir -p "$STAGE/mods" "$STAGE/MyZombieTweaks_jar"
cp -a "$MOD" "$STAGE/mods/MyZombieTweaks"
cp -a "$JAR" "$STAGE/MyZombieTweaks_jar/MyZombieTweaks.jar"
find "$STAGE" -type f -exec touch -d '2026-01-01 00:00:00' {} +

( cd "$STAGE" && zip -qr9D "$ZIP" mods MyZombieTweaks_jar )

echo "包：$ZIP"
echo "字节：$(stat -c%s "$ZIP")"
echo "SHA-256：$(sha256sum "$ZIP" | cut -d' ' -f1)"
echo "文件数：$(unzip -l "$ZIP" | tail -1 | awk '{print $2}')"
echo "版本回读：$(unzip -p "$ZIP" mods/MyZombieTweaks/common/mod.info | grep -m1 '^modversion=')"
JT=$(mktemp); unzip -qo "$ZIP" MyZombieTweaks_jar/MyZombieTweaks.jar -d "$(dirname "$JT")"; rm -f "$JT"
JARX=$(mktemp -d); unzip -qo "$STAGE/MyZombieTweaks_jar/MyZombieTweaks.jar" -d "$JARX" 2>/dev/null || true
echo "jar 版本：$(unzip -p "$STAGE/MyZombieTweaks_jar/MyZombieTweaks.jar" META-INF/MANIFEST.MF 2>/dev/null | tr -d '\r' | awk -F': ' '/Implementation-Version/{print $2}')"
rm -rf "$JARX"