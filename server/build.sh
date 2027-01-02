#!/usr/bin/env bash
# Verify every self-built server agent still compiles to the committed jar's
# classes, then assemble dist/server-bundle/ (jars + manifest) for deployment.
# Third-party jars (PZOServerEngine, ZombieBuddy) are not in git; only their
# hashes are recorded in the manifest.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
JDK="${JAVA_HOME:-/opt/jdk25/usr/lib/jvm/java-25-openjdk-amd64}"
JAVAC="$JDK/bin/javac"
JAR="$JDK/bin/jar"
[ -x "$JAVAC" ] || { echo "缺少 JDK 25: $JAVAC" >&2; exit 2; }

DIST="$ROOT/dist/server-bundle"
rm -rf "$DIST"
mkdir -p "$DIST/deploy"

# name | source dir | jar name | javac --release (must match how the committed jar was built)
AGENTS=(
  "generator-wear|patches/generator-wear|GeneratorWearAgent.jar|25"
  "food-rot|patches/food-rot|FoodRotAgent.jar|24"
  "nutrition-scale|patches/nutrition-scale|NutritionScaleAgent.jar|24"
  "myzombietweaks-agent|patches/myzombietweaks-agent|MyZombieTweaks.jar|24"
  "snow-ramp|patches/snow-ramp|SnowRampAgent.jar|24"
  "pzo-bridge-guard|patches/pzo-bridge-guard|PzoBridgeGuardAgent.jar|24"
)

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

for entry in "${AGENTS[@]}"; do
  IFS='|' read -r name srcdir jarname release <<<"$entry"
  src="$ROOT/$srcdir"
  jar="$src/$jarname"
  [ -f "$jar" ] || { echo "缺少入库 jar: $jar" >&2; exit 1; }

  echo "== $name"
  if ! python3 -c 'import json,sys; m=json.load(open(sys.argv[1],encoding="utf-8")); e=next(a for a in m["agents"] if a["jar"]==sys.argv[2]); sys.exit(0 if e.get("reproducible",True) else 3)' "$ROOT/server/manifest.json" "$jarname"; then
    echo "   源码与 jar 不一致（manifest 标记不可复现），仅打包入库 jar"
    cp "$jar" "$DIST/deploy/$jarname"
    continue
  fi
  mkdir -p "$TMP/$name/build" "$TMP/$name/ref"
  mapfile -t sources < <(find "$src" -maxdepth 1 -name '*.java' ! -name 'Test*.java' | sort)
  stubs=(); [ -d "$src/stairtest/stub" ] && stubs=(-implicit:none -sourcepath "$src/stairtest/stub")   # 只用来编译，不进 jar
  "$JAVAC" --release "$release" "${stubs[@]}" -d "$TMP/$name/build" "${sources[@]}"
  unzip -qo "$jar" -d "$TMP/$name/ref"
  rm -rf "$TMP/$name/ref/META-INF"
  if ! diff -r "$TMP/$name/build" "$TMP/$name/ref" >/dev/null; then
    echo "重编 class 与入库 jar 不一致: $name" >&2
    diff -r "$TMP/$name/build" "$TMP/$name/ref" | head -20 >&2
    exit 1
  fi
  cp "$jar" "$DIST/deploy/$jarname"
  echo "   class 一致，$(sha256sum "$jar" | cut -c1-16)…"
done

cp "$ROOT/server/manifest.json" "$DIST/deploy/server-manifest.json"
mkdir -p "$DIST/scripts"
find "$ROOT/server/scripts" -maxdepth 1 -type f -exec cp {} "$DIST/scripts/" \;
chmod +x "$DIST"/scripts/*.sh "$DIST"/scripts/*.py 2>/dev/null || true

python3 - "$DIST" "$ROOT/server/manifest.json" <<'PY'
import hashlib, json, pathlib, sys
dist = pathlib.Path(sys.argv[1])
manifest = json.loads(pathlib.Path(sys.argv[2]).read_text(encoding="utf-8"))
bad = []
for agent in manifest["agents"]:
    src = dist / "deploy" / agent["jar"]
    if not src.exists():
        continue  # third-party jars are supplied by the server itself
    digest = hashlib.sha256(src.read_bytes()).hexdigest()
    if digest != agent["sha256"]:
        bad.append("%s: manifest %s != file %s" % (agent["jar"], agent["sha256"][:16], digest[:16]))
if bad:
    raise SystemExit("manifest 哈希不符:\n  " + "\n  ".join(bad))
print("manifest 哈希核对：通过")
PY

( cd "$DIST" && sha256sum deploy/* > SHA256SUMS && sha256sum scripts/* >> SHA256SUMS )
echo "bundle: $DIST"
ls -l "$DIST/deploy"