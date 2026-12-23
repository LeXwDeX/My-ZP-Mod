#!/usr/bin/env bash
# MZTCartLoadGuard against the real game classes (see CartGuardApiTest.java). Only on the game server.
# Game files are mounted read-only into a throw-away container without network; nothing of the live server is touched.
# 用法：run.sh [MZTCartLoadGuard.lua]   退出码 0 = 通过
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
GUARD="${1:-$HERE/../../mods/MyZombieTweaks/common/media/lua/server/MZTCartLoadGuard.lua}"
PROD="${PZ_PROD_ROOT:-/DATA/AppData/ProjectZomboid}"
JDK="${MZT_JDK:-/opt/jdk25/usr/lib/jvm/java-25-openjdk-amd64}"
IMAGE=cat-server/projectzomboid-runtime:local

W=$(mktemp -d); trap 'rm -rf "$W"' EXIT
mkdir -p "$W/cls" "$W/cache"
sudo -n cat "$PROD/server/java/projectzomboid.jar" >"$W/pz.jar"
"$JDK/bin/javac" --release 24 -cp "$W/pz.jar" -d "$W/cls" "$HERE/CartGuardApiTest.java"
rm "$W/pz.jar"
cp "$GUARD" "$W/guard.lua"
GID=$(sudo -n stat -c %g "$PROD/server")   # the game files are readable for this group only
timeout 170 sudo -n docker run --rm --name "mzt-cartguard-$$" --user "$(id -u):$GID" --network none --memory 4g \
  -e LD_LIBRARY_PATH=/server/linux64:/server:/server/jre64/lib -e LANG=C.utf8 \
  -v "$PROD/server:/server:ro" -v "$W:/work" -w /server --entrypoint /server/jre64/bin/java "$IMAGE" \
  -Djava.awt.headless=true -Djava.library.path=linux64/ -Duser.home=/work/cache -Xmx3g \
  -cp /work/cls:java/projectzomboid.jar:java/. CartGuardApiTest /work/guard.lua /work/cache 2>&1