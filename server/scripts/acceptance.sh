#!/bin/bash
# Post-start acceptance for any compose project (prod or rebuilt test).
# Env: PZ_ACCEPT_TIMEOUT (default 1200), PZ_SKIP_PAUSE=1 to skip the pause test.
set -euo pipefail
ROOT="${PZ_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
cd "$ROOT"
max_wait=${PZ_ACCEPT_TIMEOUT:-1200}

# this boot only: a restarted container keeps the SERVER STARTED lines of earlier boots
started() {
  local cid since
  cid="$(docker compose ps -q pz)" && [[ -n "$cid" ]] || return 1
  since="$(docker inspect -f '{{.State.StartedAt}}' "$cid")" || return 1
  docker compose logs --no-color --since "$since" pz 2>&1 | grep -F '*** SERVER STARTED' >/dev/null
}

until started; do
  status="$(docker compose ps -q pz | xargs -r docker inspect --format '{{.State.Status}}' 2>/dev/null || true)"
  if (( SECONDS > max_wait )) || [[ "$status" != running ]]; then
    echo "Server did not reach ready state (status=${status:-none})"
    exit 1
  fi
  sleep 5
done

python3 deploy/check-load.py

python3 - <<'PY'
import json, subprocess
cid = subprocess.check_output(["docker", "compose", "ps", "-q", "pz"], text=True).strip()
cfg = json.loads(subprocess.check_output(["docker", "inspect", cid], text=True))[0]["HostConfig"]
print("memory limit bytes:", cfg["Memory"], "swap:", cfg["MemorySwap"])
if cfg["Memory"] == 0:
    raise SystemExit("no memory limit set on the container")
if cfg["MemorySwap"] not in (0, cfg["Memory"]):
    raise SystemExit("unexpected swap limit: %s" % cfg["MemorySwap"])
PY

PYTHONPATH=deploy python3 - <<'PY'
import re, subprocess
import lib
ini = lib.ini()
ports = [int(ini["DefaultPort"])]
if ini.get("UDPPort"):
    ports.append(int(ini["UDPPort"]))
for port in ports:
    out = subprocess.run(["ss", "-Hlun", "sport = :%d" % port], capture_output=True, text=True).stdout
    if not out.strip():
        raise SystemExit("UDP port %d is not listening" % port)
    print("UDP %d: %s" % (port, out.strip().splitlines()[0]))
PY

if [[ "${PZ_SKIP_PAUSE:-0}" != "1" ]]; then
  python3 deploy/test-pause.py
fi

# last: waits until 65 s after SERVER STARTED, late startup work can still break a mod
python3 deploy/check-lua-errors.py

# another agent can load a class before MyZombieTweaks.jar starts; its patch is then silently missing (0.3.67)
cid="$(docker compose ps -q pz)"
patches="$(docker compose logs --no-color --since "$(docker inspect -f '{{.State.StartedAt}}' "$cid")" pz 2>&1 \
  | grep -F -e '[MyZombieTweaks] Patched BaseVehicle' -e '[MyZombieTweaks] Patched IsoGridSquare: mains power on every square' -e '[MyZombieTweaks] Unexpected IsoGridSquare' -e '[MyZombieTweaks] Could not' || true)"
if [[ "$patches" != *'Patched BaseVehicle'* || "$patches" != *'Patched IsoGridSquare: mains power on every square'* || "$patches" == *'Could not'* ]]; then
  echo "MyZombieTweaks.jar patches incomplete: ${patches:-no BaseVehicle / IsoGridSquare line}"
  exit 1
fi
echo 'MyZombieTweaks.jar patched BaseVehicle and IsoGridSquare'

echo 'ACCEPTANCE PASSED'
