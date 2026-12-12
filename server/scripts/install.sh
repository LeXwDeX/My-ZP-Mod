#!/bin/bash
set -euo pipefail
mkdir -p /steam/cmd
if [[ ! -x /steam/cmd/steamcmd.sh ]]; then
  curl -fsSL --retry 3 https://steamcdn-a.akamaihd.net/client/installer/steamcmd_linux.tar.gz | tar -xz -C /steam/cmd
fi
/steam/cmd/steamcmd.sh +@sSteamCmdForcePlatformType linux +force_install_dir /server +login anonymous +app_info_update 1 +app_update 380870 "$@" validate +quit
test -f /server/start-server.sh
