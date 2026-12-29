#!/bin/bash
# Publish dist/MyZombieTweaks-<version>.zip to the shared NAS folder, on the game server: publish.sh <stage|promote|check> <version> <sha256>
# stage: check the ZIP and put it into the candidate folder. promote (only after live.sh said RELEASE_OK): put it live,
# copying only the files that differ from the last package. check: compare every live file; may run beside the client's installer.
set -euo pipefail
ACT="${1:?stage|promote|check}"; VER="${2:?version}"; SHA="${3:?sha256}"
R="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
S="${MZT_SHARE:-/DATA/Mount/NAS2/pz}/模组发布"
NAME=MyZombieTweaks-$VER.zip; ZIP=$R/dist/$NAME
LIVE=$S/MyZombieTweaks_lua; JAR=$S/MyZombieTweaks_jar/MyZombieTweaks.jar
die() { echo "BLOCKED: $*" >&2; exit 1; }
sha() { sha256sum "$1" | cut -d' ' -f1; }
hashes() { ( cd "$1" && find . -type f -print0 | xargs -0 -r -P16 -n1 sha256sum | awk '{h=$1; sub(/^[^ ]+  /,""); print $0 "\t" h}' | LC_ALL=C sort ); }
[ -d "$S/发布包" ] || die "NAS folder missing: $S"
[ "$(sha "$ZIP")" = "${SHA,,}" ] || die "zip hash"
W=$(mktemp -d /tmp/mzt-pub.XXXX); trap 'rm -rf "$W"' EXIT
unzip -q "$ZIP" -d "$W/x" || die unzip
N=$W/x/mods/MyZombieTweaks
grep -qx "modversion=$VER" "$N/common/mod.info" || die "zip version"
case "$ACT" in
  stage)
    mkdir -p "$S/发布候选"
    cp "$ZIP" "$S/发布候选/$NAME"
    [ "$(sha "$S/发布候选/$NAME")" = "${SHA,,}" ] || die "shared zip hash"
    echo "STAGED $NAME" ;;
  promote)
    [ "$(sha "$S/发布候选/$NAME")" = "${SHA,,}" ] || die "shared zip hash (stage first)"
    OLD=$(find "$S/发布包" -maxdepth 1 -name 'MyZombieTweaks-*.zip' | sort -V | tail -n1)
    if [ -n "$OLD" ]; then unzip -q "$OLD" -d "$W/old" || die "old unzip"; hashes "$W/old/mods/MyZombieTweaks" > "$W/o"; else hashes "$LIVE" > "$W/o"; fi
    hashes "$N" > "$W/n"
    LC_ALL=C comm -13 "$W/o" "$W/n" | cut -f1 > "$W/copy"
    LC_ALL=C comm -23 <(cut -f1 "$W/o") <(cut -f1 "$W/n") > "$W/gone"
    while IFS= read -r f; do
      mkdir -p "$(dirname "$LIVE/$f")"; cp "$N/$f" "$LIVE/$f"
      cmp -s "$N/$f" "$LIVE/$f" || die "copy $f"
    done < "$W/copy"
    while IFS= read -r f; do rm -f "$LIVE/$f"; done < "$W/gone"
    cp "$W/x/MyZombieTweaks_jar/MyZombieTweaks.jar" "$JAR"
    cmp -s "$W/x/MyZombieTweaks_jar/MyZombieTweaks.jar" "$JAR" || die jar
    mv "$S/发布候选/$NAME" "$S/发布包/$NAME"
    find "$S/发布包" -maxdepth 1 -name 'MyZombieTweaks-*.zip' ! -name "$NAME" -delete
    echo "PROMOTED $VER copied $(wc -l < "$W/copy") removed $(wc -l < "$W/gone")" ;;
  check)
    hashes "$N" > "$W/n"; hashes "$LIVE" > "$W/l"
    BAD=$(LC_ALL=C comm -3 "$W/n" "$W/l" | sed 's/^\t//' | cut -f1 | sort -u)
    [ -z "$BAD" ] || die "shared folder differs: $(head -n5 <<<"$BAD")"
    cmp -s "$W/x/MyZombieTweaks_jar/MyZombieTweaks.jar" "$JAR" || die jar
    [ "$(sha "$S/发布包/$NAME")" = "${SHA,,}" ] || die "published zip hash"
    echo "SHARED_OK $(wc -l < "$W/n")" ;;
  *) die "unknown action $ACT" ;;
esac
