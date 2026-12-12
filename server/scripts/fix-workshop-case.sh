#!/bin/bash
set -euo pipefail
mods=/server/steamapps/workshop/content/108600/3786120850/mods
actual="$mods/Tactical Flashlight Animation/42/media/AnimSets/player/maskingleft/holdingTacticalTorchLeft.xml"
alias="$mods/tactical flashlight animation/42/media/animsets/player/maskingleft/holdingtacticaltorchleft.xml"
if [[ -f "$actual" && ! -e "$alias" ]]; then
  mkdir -p -- "$(dirname -- "$alias")"
  ln -sT -- "$actual" "$alias"
fi
