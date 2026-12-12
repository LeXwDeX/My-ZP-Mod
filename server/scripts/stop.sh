#!/bin/bash
# Stop the compose project gracefully: RCON quit, wait, then docker compose stop.
# Works for any project because the root is derived from this script's location.
set -euo pipefail
ROOT="${PZ_ROOT:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
cd "$ROOT"
if [[ -n "$(docker compose ps -q pz)" ]] && python3 deploy/rcon.py quit; then
  if timeout 115 docker compose wait pz; then
    exit 0
  fi
fi
exec docker compose stop pz
