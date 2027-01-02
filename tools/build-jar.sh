#!/usr/bin/env bash
# 重编 MyZombieTweaks.jar（JDK 25，--release 24，与仓库 README 一致）
# 用法：build-jar.sh [--write]   默认只编到临时目录并比对；--write 才覆盖仓库 jar
set -euo pipefail

ROOT="${1:-/DATA/Coding/My-ZP-Mod}"
[ "${1:-}" = "--write" ] && ROOT="/DATA/Coding/My-ZP-Mod"
WRITE=0
[ "${1:-}" = "--write" ] && WRITE=1

JDK="/opt/jdk25/usr/lib/jvm/java-25-openjdk-amd64/bin"
SRC="$ROOT/patches/myzombietweaks-agent"
[ -x "$JDK/javac" ] || { echo "缺少 JDK 25：$JDK"; exit 2; }

BUILD=$(mktemp -d)
trap 'rm -rf "$BUILD"' EXIT
"$JDK/javac" --release 24 -implicit:none -sourcepath "$SRC/stairtest/stub" -d "$BUILD" \
  "$SRC/MyZombieTweaksRuntime.java" "$SRC/MyZombieTweaksAgent.java" "$SRC/StairView.java"
mkdir -p "$BUILD/META-INF" && cp -r "$SRC/licenses" "$BUILD/META-INF/licenses"   # StairView 来自 Staircast（LGPL v3），源码一起给
cp "$SRC/StairView.java" "$BUILD/META-INF/licenses/"
"$JDK/jar" --create --file "$BUILD/out.jar" --manifest "$SRC/MANIFEST.MF" -C "$BUILD" .

echo "编出：$(stat -c%s "$BUILD/out.jar") 字节"
echo "Implementation-Version：$(unzip -p "$BUILD/out.jar" META-INF/MANIFEST.MF | tr -d '\r' | awk -F': ' '/Implementation-Version/{print $2}')"

REF=$(mktemp -d); unzip -qo "$SRC/MyZombieTweaks.jar" -d "$REF"
diff=0
while IFS= read -r c; do
  cmp -s "$c" "$REF/${c#$BUILD/}" || { diff=$((diff+1)); echo "DIFF ${c#$BUILD/}"; }
done < <(find "$BUILD" -name '*.class' | sort)
echo "与仓库 jar 的 class 差异：$diff"
rm -rf "$REF"

if [ "$WRITE" -eq 1 ]; then
  cp "$BUILD/out.jar" "$SRC/MyZombieTweaks.jar"
  echo "已覆盖：$SRC/MyZombieTweaks.jar（记得改 MANIFEST.MF 的 Implementation-Version 并提交）"
else
  echo "（只比对，未写回；加 --write 才覆盖仓库 jar）"
fi