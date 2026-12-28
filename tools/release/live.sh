#!/bin/bash
# Release dist/MyZombieTweaks-<version>.zip to the live server, as root: live.sh <version> <sha256>
# Prints JOINABLE as soon as players can connect, RELEASE_OK after the checks, BLOCKED (old version restored) otherwise.
# Every restart also downloads the workshop updates; the last step compares them with Steam.
set -uo pipefail
VER="$1"; SHA="$2"
R="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"; P=/DATA/AppData/ProjectZomboid
ZIP=$R/dist/MyZombieTweaks-$VER.zip; B=$R/dist/server-bundle
DIRS="$P/data/mods/MyZombieTweaks $P/steam/Zomboid/mods/MyZombieTweaks"
DEP="MyZombieTweaks.jar server-manifest.json acceptance.sh"
say() { echo "$(date +%T) $*"; }
blocked() { say "BLOCKED: $*"; exit 1; }
rcon() { ( cd $P && python3 deploy/rcon.py "$@" ); }
empty() { local o; o=$(rcon players) || return 1; grep -F 'Players connected (0)' <<<"$o" >/dev/null; }
[ "$(hostname)" = cat-server ] || blocked host
[ "$(sha256sum "$ZIP" | cut -d' ' -f1)" = "$SHA" ] || blocked "zip hash"
empty || blocked "WAITING_EMPTY"
W=$(mktemp -d /tmp/mzt-rel.XXXX); trap 'rm -rf "$W"' EXIT
unzip -q "$ZIP" -d "$W" || blocked unzip
N=$W/mods/MyZombieTweaks
grep -qx "modversion=$VER" $N/common/mod.info || blocked "zip version"
cmp -s "$W/MyZombieTweaks_jar/MyZombieTweaks.jar" "$B/deploy/MyZombieTweaks.jar" || blocked "bundle jar differs from zip"
grep -qF "$(sha256sum "$B/deploy/MyZombieTweaks.jar" | cut -d' ' -f1)" "$B/deploy/server-manifest.json" || blocked "bundle manifest"
rcon save || blocked save
sleep 2
D=/DATA/Backup/ProjectZomboid/manual-mzt-$VER-$(date -u +%Y%m%dT%H%M%SZ); mkdir -p "$D/deploy" || blocked mkdir
cp -a $P/data/Server/MyZombie.ini $P/data/Server/MyZombie_SandboxVars.lua "$D/" || blocked cfg
sqlite3 $P/data/db/MyZombie.db ".backup '$D/MyZombie.db'" || blocked db
rc=0; tar -C $P/data -cf "$D/world-MyZombie.tar" Saves/Multiplayer/MyZombie || rc=$?; [ $rc -le 1 ] || blocked "world tar $rc"
tar -C $P/data/mods -cf "$D/mods-data.tar" MyZombieTweaks & a=$!; tar -C $P/steam/Zomboid/mods -cf "$D/mods-steam.tar" MyZombieTweaks & b=$!
wait $a || blocked tar1; wait $b || blocked tar2
for f in $DEP; do cp -a $P/deploy/$f "$D/deploy/" || blocked "backup $f"; done
for f in MyZombie.ini MyZombie_SandboxVars.lua MyZombie.db world-MyZombie.tar mods-data.tar mods-steam.tar; do [ -s "$D/$f" ] || blocked "empty $f"; done
say "backup $D"
STARTED=0
restart() { systemctl restart projectzomboid; }
rollback() {
  # players may already be in after JOINABLE: never throw them out, a person decides
  [ $STARTED = 0 ] || empty || blocked "$* - players are online, nothing rolled back, backup $D"
  say "ROLLBACK: $*"; local f
  for f in $DEP; do cat "$D/deploy/$f" > $P/deploy/$f; done; PZ_ROOT=$P python3 $P/deploy/prepare.py >/dev/null
  rm -rf $DIRS; tar -C $P/data/mods -xpf "$D/mods-data.tar"; tar -C $P/steam/Zomboid/mods -xpf "$D/mods-steam.tar"
  [ $STARTED = 0 ] || restart
  blocked "$*"
}
for d in $DIRS; do rsync -a --checksum --delete --chown=pzserver:pzserver $N/ $d/ && diff -rq $N $d || rollback "copy $d"; done
cat $B/deploy/MyZombieTweaks.jar > $P/deploy/MyZombieTweaks.jar && cat $B/deploy/server-manifest.json > $P/deploy/server-manifest.json \
  && cat $B/scripts/acceptance.sh > $P/deploy/acceptance.sh && PZ_ROOT=$P python3 $P/deploy/prepare.py >/dev/null || rollback "jar"
empty || rollback "player joined before the restart"
STARTED=1; restart || rollback restart
CID=$(cd $P && docker compose ps -q pz); ST=$(docker inspect -f '{{.State.StartedAt}}' $CID)
log() { docker logs --since "$ST" $CID 2>&1; }
for i in $(seq 300); do log | grep -F '*** SERVER STARTED' >/dev/null && break; [ "$(docker inspect -f '{{.State.Status}}' $CID)" = running ] || rollback "container stopped"; sleep 2; done
log | grep -F '*** SERVER STARTED' >/dev/null || rollback "not started"
say "JOINABLE $VER"
# The empty-world pause test (2 min) only after a game or server program change: PZ_SKIP_PAUSE=0
( cd $P && PZ_SKIP_PAUSE=${PZ_SKIP_PAUSE:-1} bash deploy/acceptance.sh ) > /tmp/mzt-acc-$VER.log 2>&1 || { tail -20 /tmp/mzt-acc-$VER.log; rollback acceptance; }
tail -4 /tmp/mzt-acc-$VER.log
L=$(log)
grep -F "server tuning active ($VER)" <<<"$L" >/dev/null || rollback "tuning version"
grep -F 'mod "MyZombieTweaks"' <<<"$L" >/dev/null || rollback "no mod override line"
X=$(grep -iE 'checksum mismatch|do not match' <<<"$L"); [ -z "$X" ] || { head -5 <<<"$X"; rollback checksum; }
for d in $DIRS; do grep -qx "modversion=$VER" $d/common/mod.info || rollback "version $d"; done
rcon players || rollback rcon
say RELEASE_OK
python3 -I "$R/tools/release/workshop_check.py"
