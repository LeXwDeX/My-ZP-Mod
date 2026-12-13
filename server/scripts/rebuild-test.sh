#!/bin/bash
# Rebuild the disposable test server from the production server.
#
# Rule (AGENTS.md): the test server is NEVER patched incrementally. It is
# re-created from prod's current config/mods/agents, then test-only overrides
# (ports, name, memory) are applied. Whatever the old test root looked like is
# discarded.
#
# Run on the docker host as root, e.g.:
#   ssh lex@10.0.1.200 'sudo bash -s -- --yes --bundle /tmp/server-bundle' < rebuild-test.sh
#
# Options:
#   --yes             actually do it (default: dry-run summary)
#   --bundle DIR      server bundle (deploy/*.jar + server-manifest.json + scripts)
#   --mod-dir DIR     candidate MOD directory containing common/mod.info
#                     (replaces the prod MyZombieTweaks copy in the test root)
#   --keep            leave the test server running after acceptance
#   --keep-root       stop but keep the test root (debug only)
#   --skip-acceptance skip acceptance (debug only)
set -euo pipefail

PROD=${PZ_PROD_ROOT:-/DATA/AppData/ProjectZomboid}
TEST=${PZ_TEST_ROOT:-/DATA/AppData/ProjectZomboid_test}
BACKUP=${PZ_BACKUP_ROOT:-/DATA/Backup/ProjectZomboid}
SERVER_NAME=MyZombie_test
TEST_PORT=16264
TEST_UDP_PORT=16265
TEST_RCON_PORT=27016
BIND_IP=${PZ_BIND_IP:-192.168.50.200}

APPLY=0
KEEP=0
KEEP_ROOT=0
SKIP_ACCEPTANCE=0
BUNDLE=""
MOD_DIR=""
CAND_VERSION=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --yes) APPLY=1; shift ;;
    --keep) KEEP=1; shift ;;
    --keep-root) KEEP_ROOT=1; shift ;;
    --skip-acceptance) SKIP_ACCEPTANCE=1; shift ;;
    --bundle) BUNDLE="${2:?}"; shift 2 ;;
    --mod-dir) MOD_DIR="${2:?}"; shift 2 ;;
    *) echo "unknown option: $1" >&2; exit 2 ;;
  esac
done

if [[ -n "$MOD_DIR" ]]; then
  [[ -f "$MOD_DIR/common/mod.info" ]] || { echo "candidate mod.info missing: $MOD_DIR/common/mod.info" >&2; exit 1; }
  CAND_VERSION=$(sed -n 's/^modversion=//p' "$MOD_DIR/common/mod.info" | head -n 1)
  [[ -n "$CAND_VERSION" ]] || { echo "candidate modversion missing: $MOD_DIR/common/mod.info" >&2; exit 1; }
fi

echo "prod=$PROD"
echo "test=$TEST"
echo "bundle=${BUNDLE:-<none>}"
echo "mod_dir=${MOD_DIR:-<prod baseline>}${CAND_VERSION:+ (version $CAND_VERSION)}"
if [[ $APPLY -eq 0 ]]; then
  echo "dry-run: pass --yes to rebuild"
  exit 0
fi

[[ -f "$PROD/compose.yaml" ]] || { echo "prod compose.yaml missing" >&2; exit 1; }

# 1. stop old test project if it exists at all
if [[ -f "$TEST/compose.yaml" ]]; then
  ( cd "$TEST" && docker compose down --remove-orphans ) || true
fi

# 2. discard the old test root (keep the two most recent discards)
TS=$(date -u +%Y%m%dT%H%M%SZ)
mkdir -p "$BACKUP/discarded-test"
if [[ -d "$TEST" ]]; then
  mv "$TEST" "$BACKUP/discarded-test/$TS"
  ls -1dt "$BACKUP"/discarded-test/* | tail -n +3 | xargs -r rm -rf
fi
mkdir -p "$TEST/data"

# 3. copy the production baseline (config, mods, agents, game install)
rsync -a --delete "$PROD/server/" "$TEST/server/"
rsync -a --delete "$PROD/steam/" "$TEST/steam/"
rsync -a --delete "$PROD/data/mods/" "$TEST/data/mods/"
rsync -a --delete --exclude '*.bak*' --exclude '*.mods-order-manual*' "$PROD/data/Server/" "$TEST/data/Server/"
mkdir -p "$TEST/data/db"
sqlite3 "$PROD/data/db/MyZombie.db" ".backup '$TEST/data/db/MyZombie_test.db'"
rsync -a --delete "$PROD/deploy/" "$TEST/deploy/"
mkdir -p "$TEST/data/Saves/Multiplayer"
cp "$PROD/.env" "$TEST/.env"

# 3b. overlay the candidate MOD on both server-side copies. The test server is
#     rebuilt from prod first, so this is the only difference from prod.
if [[ -n "$MOD_DIR" ]]; then
  mkdir -p "$TEST/data/mods/MyZombieTweaks" "$TEST/steam/Zomboid/mods/MyZombieTweaks"
  # --checksum: package.sh pins every mtime, so a same-length edit (0.3.15 -> 0.3.16)
  # looks unchanged to the size+mtime quick check of rsync and the OLD file would be kept.
  rsync -a --checksum --delete "$MOD_DIR/" "$TEST/data/mods/MyZombieTweaks/"
  rsync -a --checksum --delete "$MOD_DIR/" "$TEST/steam/Zomboid/mods/MyZombieTweaks/"
  for copy in "$TEST/data/mods/MyZombieTweaks" "$TEST/steam/Zomboid/mods/MyZombieTweaks"; do
    diff -rq "$MOD_DIR" "$copy" >/dev/null || { echo "candidate MOD differs from $copy after overlay" >&2; exit 1; }
  done
  echo "candidate MOD overlaid: $CAND_VERSION"
fi

# 4. test-only compose (memory cap + separate ports)
cat > "$TEST/compose.yaml" <<'YAML'
services:
  pz:
    image: cat-server/projectzomboid-runtime:local
    build: .
    user: "${PZ_UID}:${PZ_GID}"
    init: true
    stdin_open: true
    tty: true
    restart: "no"
    mem_limit: 10g
    memswap_limit: 10g
    stop_grace_period: 120s
    working_dir: /server
    entrypoint: ["/bin/bash", "/deploy/start.sh"]
    command: ["-servername", "MyZombie_test"]
    environment:
      - LANG=C.utf8
      - LC_ALL=C.utf8
    ports:
      - "__PZ_BIND_IP__:16264:16264/udp"
      - "__PZ_BIND_IP__:16265:16265/udp"
      - "__PZ_BIND_IP__:27016:27016/tcp"
    volumes:
      - ./server:/server
      - ./steam:/steam
      - ./data:/zomboid
      - ./deploy:/deploy:ro
YAML
sed -i "s/__PZ_BIND_IP__/${BIND_IP}/g" "$TEST/compose.yaml"
grep -q "${BIND_IP}:16264:16264/udp" "$TEST/compose.yaml" || { echo "test port bind substitution failed" >&2; exit 1; }

# 5. derive the test ini/sandbox from production, then apply test overrides
python3 - "$TEST" "$SERVER_NAME" "$TEST_PORT" "$TEST_UDP_PORT" "$TEST_RCON_PORT" <<'PY'
import pathlib, re, shutil, sys
root, name, port, udp, rcon = pathlib.Path(sys.argv[1]), sys.argv[2], sys.argv[3], sys.argv[4], sys.argv[5]
server_dir = root / "data/Server"
prod_ini = server_dir / "MyZombie.ini"
test_ini = server_dir / (name + ".ini")
shutil.copyfile(prod_ini, test_ini)
overrides = {
    "DefaultPort": port,
    "UDPPort": udp,
    "RCONPort": rcon,
    "PublicName": "PZ Test (rebuilt)",
}
lines = []
for line in test_ini.read_text(encoding="utf-8-sig").splitlines():
    key = line.split("=", 1)[0]
    if key in overrides:
        line = "%s=%s" % (key, overrides.pop(key))
    lines.append(line)
test_ini.write_text("\n".join(lines) + "\n", encoding="utf-8")
if overrides:
    raise SystemExit("ini keys not found: %s" % overrides)
for kind in ("SandboxVars.lua", "spawnpoints.lua", "spawnregions.lua"):
    src = server_dir / ("MyZombie_" + kind)
    if src.exists():
        shutil.copyfile(src, server_dir / (name + "_" + kind))
for extra in ("MyZombie.ini", "MyZombie_SandboxVars.lua", "MyZombie_spawnpoints.lua", "MyZombie_spawnregions.lua"):
    (server_dir / extra).unlink(missing_ok=True)
print("ini/sandbox derived:", test_ini.name)
PY

# 6. overlay the server bundle (agents + manifest + parametrized scripts)
if [[ -n "$BUNDLE" ]]; then
  [[ -f "$BUNDLE/deploy/server-manifest.json" ]] || { echo "bundle missing manifest" >&2; exit 1; }
  cp -f "$BUNDLE"/deploy/*.jar "$TEST/deploy/"
  cp -f "$BUNDLE/deploy/server-manifest.json" "$TEST/deploy/"
  if [[ -d "$BUNDLE/scripts" ]]; then cp -a "$BUNDLE"/scripts/. "$TEST/deploy/"; fi
  chmod +x "$TEST"/deploy/*.sh 2>/dev/null || true
fi

# 6b. container user ownership (files above were written as root)
PZ_UID=$(sed -n 's/^PZ_UID=//p' "$TEST/.env"); PZ_GID=$(sed -n 's/^PZ_GID=//p' "$TEST/.env")
chown -R "${PZ_UID:-1000}:${PZ_GID:-1000}" "$TEST/data" "$TEST/deploy" "$TEST/compose.yaml" "$TEST/.env"
if [[ -n "$MOD_DIR" && -d "$TEST/steam/Zomboid/mods/MyZombieTweaks" ]]; then
  chown -R "${PZ_UID:-1000}:${PZ_GID:-1000}" "$TEST/steam/Zomboid/mods/MyZombieTweaks"
fi

# 7. regenerate vmArgs from the manifest (fails on any hash mismatch)
PZ_ROOT="$TEST" PZ_XMS=4g PZ_XMX=6g python3 "$TEST/deploy/prepare.py"
[[ -n "${PZ_UID:-}" ]] && chown "${PZ_UID}:${PZ_GID}" "$TEST/deploy/java-tool-options.env" "$TEST/server/ProjectZomboid64.json"

# 8. start + accept
cd "$TEST"
docker compose up -d
if [[ $SKIP_ACCEPTANCE -eq 0 ]]; then
  PZ_ROOT="$TEST" bash deploy/acceptance.sh
fi

if [[ -n "$CAND_VERSION" ]]; then
  if ! docker compose logs --no-color pz 2>&1 | grep -F "server tuning active ($CAND_VERSION)" >/dev/null; then
    echo "candidate version not observed in startup log: $CAND_VERSION" >&2
    exit 1
  fi
  echo "candidate version observed: $CAND_VERSION"
fi

if [[ $KEEP -eq 0 ]]; then
  if [[ $KEEP_ROOT -eq 0 ]]; then
    ( cd "$TEST" && docker compose down --remove-orphans ) || true
    cd /
    rm -rf "$TEST"
    echo "test server rebuilt, validated, stopped and removed (cleanup complete)"
  else
    PZ_ROOT="$TEST" bash deploy/stop.sh
    echo "test server rebuilt, validated and stopped (root kept: $TEST)"
  fi
else
  echo "test server rebuilt and left running"
fi