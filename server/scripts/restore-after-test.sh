#!/bin/bash
set -euo pipefail
umask 077
cd /DATA/AppData/ProjectZomboid
backup=/DATA/Backup/ProjectZomboid
report="$backup/acceptance"
grep -Fxq 'ACCEPTANCE PASSED' "$report/report.log"
test ! -e "$report/test-data"
(cd "$backup" && sha256sum -c MyZombie.tar.gz.sha256)
restore="$(mktemp -d /DATA/AppData/ProjectZomboid/restore.XXXXXXXX)"
tar -xzf "$backup/MyZombie.tar.gz" -C "$restore" --no-same-owner --no-same-permissions
python3 - "$backup/MyZombie.tar.gz" "$restore" <<'PY'
import hashlib
from pathlib import Path
import sqlite3
import sys
import tarfile

archive, target = sys.argv[1], Path(sys.argv[2])
count = 0
with tarfile.open(archive, "r:gz") as source:
    for member in source:
        if not member.isfile():
            continue
        with source.extractfile(member) as archived, (target / member.name).open("rb") as restored:
            if hashlib.file_digest(archived, "sha256").digest() != hashlib.file_digest(restored, "sha256").digest():
                raise SystemExit(f"Restoration verification failed for {member.name}")
        count += 1
print(f"Verified {count} restored files against the backup")
for name in ("db/MyZombie.db", "Saves/Multiplayer/MyZombie/players.db", "Saves/Multiplayer/MyZombie/vehicles.db"):
    with sqlite3.connect((target / name).resolve().as_uri() + "?mode=ro") as db:
        if db.execute("pragma quick_check").fetchone()[0] != "ok":
            raise SystemExit(f"Database check failed for {name}")
        if name.endswith("players.db"):
            print("Restored characters:", db.execute("select count(*) from networkPlayers").fetchone()[0])
PY
grep -Fxq 'PauseEmpty=true' "$restore/Server/MyZombie.ini" || grep -Fxq $'PauseEmpty=true\r' "$restore/Server/MyZombie.ini"
chown -R pzserver:pzserver "$restore"
chmod 0750 "$restore"
result="$(python3 deploy/rcon.py players)"
grep -Eiq 'Players connected[[:space:]]*\([[:space:]]*0[[:space:]]*\)' <<< "$result"
./deploy/stop.sh
docker logs projectzomboid-pz-1 > "$report/server-trial.log" 2>&1
test "$(docker inspect --format '{{.State.Status}} {{.State.ExitCode}}' projectzomboid-pz-1)" = 'exited 0'
grep -i 'Saving finish' "$report/server-trial.log" | tail -1
mv -T data "$report/test-data"
if ! mv -T "$restore" data; then
  mv -T "$report/test-data" data
  exit 1
fi
docker compose up -d --force-recreate --no-deps pz
echo 'RESTORED AND STARTED'
