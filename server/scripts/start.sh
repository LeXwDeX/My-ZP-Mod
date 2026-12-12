#!/bin/bash
# Container entrypoint. Runs inside the PZ container: all paths are container paths.
set -euo pipefail
umask 077
cd /server
export PATH="/server/jre64/bin:$PATH"
export LD_LIBRARY_PATH="/server/linux64:/server:/server/jre64/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
if [[ -f /server/jre64/lib/libjsig.so ]]; then
  export LD_PRELOAD="/server/jre64/lib/libjsig.so${LD_PRELOAD:+:$LD_PRELOAD}"
fi
/bin/bash /deploy/fix-workshop-case.sh
# Agents that must go through JAVA_TOOL_OPTIONS are generated from
# deploy/server-manifest.json by prepare.py; never hand-edit this file.
if [[ -f /deploy/java-tool-options.env ]]; then
  # shellcheck disable=SC1091
  source /deploy/java-tool-options.env
fi
exec ./ProjectZomboid64 -cachedir=/zomboid "$@"
