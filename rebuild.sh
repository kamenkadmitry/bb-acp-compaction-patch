#!/usr/bin/env bash
set -euo pipefail

# Rebuild patched provider-acp artifacts for bb version $1 from upstream source.
# Fetches the release tag, cherry-picks the vendor-compaction dialect commit,
# builds the bundled plugin and installs it over the bb-app dist.

VER="${1:?usage: rebuild.sh <bb-version>}"
TAG="desktop-v$VER"
WORK="$HOME/src/bb-rebuild-$VER"
UPSTREAM="https://github.com/get-bb/bb.git"
FORK="https://github.com/kamenkadmitry/bb.git"
VENDOR_COMMIT="e9cb5dab"
MARKER='_cognition.ai/compaction'

export PATH="$HOME/.local/pnpm-shim:$HOME/.local/bin:/usr/local/bin:/usr/bin:/bin"
export TURBO_TELEMETRY_DISABLED=1

echo "[rebuild] bb $VER from tag $TAG"
rm -rf "$WORK"
git clone --quiet --depth 1 --branch "$TAG" "$UPSTREAM" "$WORK"
cd "$WORK"
git remote add fork "$FORK" 2>/dev/null || true
git fetch --quiet --depth 50 fork acp-devin-compaction-notification
if ! git cherry-pick "$VENDOR_COMMIT" >/dev/null 2>&1; then
  git cherry-pick --abort >/dev/null 2>&1 || true
  echo "[rebuild] ERROR: vendor patch does not apply cleanly on $TAG"
  exit 1
fi

echo "[rebuild] installing dependencies"
pnpm install --frozen-lockfile --silent >/dev/null 2>&1 || pnpm install --silent >/dev/null

echo "[rebuild] building provider-acp bundle"
pnpm exec turbo run prepare:bundled --filter=bb-plugin-provider-acp >/dev/null

SRC="$WORK/plugins/provider-acp/.bundled-runtime/dist"
[ -f "$SRC/host.js" ] || { echo "[rebuild] ERROR: build output missing"; exit 1; }
grep -q "$MARKER" "$SRC/host.js" || { echo "[rebuild] ERROR: marker missing in build output"; exit 1; }

INST=""
for root in "$(npm root -g 2>/dev/null || true)" "$HOME/.local/lib/node_modules" /usr/local/lib/node_modules /usr/lib/node_modules; do
  [ -n "$root" ] || continue
  cand="$root/bb-app/server/dist/builtin-plugins/provider-acp/dist"
  if [ -f "$cand/host.js" ]; then INST="$cand"; break; fi
done
[ -n "$INST" ] || { echo "[rebuild] ERROR: installed provider-acp dist not found"; exit 1; }

SDK_INSTALLED="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["sdkVersion"])' "$INST/host.meta.json" 2>/dev/null || echo unknown)"
SDK_BUILT="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["sdkVersion"])' "$SRC/host.meta.json")"
if [ "$SDK_INSTALLED" != "$SDK_BUILT" ]; then
  echo "[rebuild] ERROR: sdkVersion mismatch installed=$SDK_INSTALLED built=$SDK_BUILT"
  exit 1
fi

BK="$INST/.pre-compaction-patch-backup"
if [ ! -d "$BK" ]; then
  mkdir -p "$BK"
  cp "$INST/host.js" "$INST/server.js" "$INST/host.meta.json" "$INST/server.meta.json" "$BK/"
fi
cp "$SRC/host.js" "$SRC/server.js" "$SRC/host.meta.json" "$SRC/server.meta.json" "$INST/"
grep -q "$MARKER" "$INST/host.js" || { echo "[rebuild] ERROR: copy verification failed"; exit 1; }
echo "[rebuild] installed into $INST"
