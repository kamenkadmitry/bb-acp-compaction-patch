#!/usr/bin/env bash
set -euo pipefail

# bb provider-acp compaction patch installer (bb 0.50.1 only)
# Applies the Devin vendor-compaction dialect patch to the installed builtin provider-acp plugin.

EXPECTED_BB_VERSION="0.50.1"
PKG_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

log() { printf '[patch] %s\n' "$*"; }
fail() { printf '[patch] ERROR: %s\n' "$*" >&2; exit 1; }

command -v bb >/dev/null 2>&1 || fail "bb CLI not found in PATH"
BB_VERSION="$(bb --version 2>/dev/null | head -1 | tr -d '[:space:]')"
[ "$BB_VERSION" = "$EXPECTED_BB_VERSION" ] || fail "bb version is '$BB_VERSION', patch is built for exactly $EXPECTED_BB_VERSION — rebuild required"

INST=""
for root in "$(npm root -g 2>/dev/null)" "$HOME/.local/lib/node_modules" /usr/local/lib/node_modules /usr/lib/node_modules; do
  [ -n "$root" ] || continue
  cand="$root/bb-app/server/dist/builtin-plugins/provider-acp/dist"
  if [ -f "$cand/host.js" ]; then INST="$cand"; break; fi
done
[ -n "$INST" ] || fail "bb-app builtin provider-acp dist not found in any npm root"

SDK_INSTALLED="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["sdkVersion"])' "$INST/host.meta.json" 2>/dev/null || echo unknown)"
SDK_PATCH="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["sdkVersion"])' "$PKG_DIR/files/host.meta.json")"
[ "$SDK_INSTALLED" = "$SDK_PATCH" ] || fail "sdkVersion mismatch: installed '$SDK_INSTALLED' vs patch '$SDK_PATCH'"

if grep -q '_cognition.ai/compaction' "$INST/host.js" 2>/dev/null; then
  log "patch already applied in $INST — nothing to do"
  exit 0
fi

BK="$INST/.pre-compaction-patch-backup"
if [ ! -d "$BK" ]; then
  mkdir -p "$BK"
  cp "$INST/host.js" "$INST/server.js" "$INST/host.meta.json" "$INST/server.meta.json" "$BK/"
  log "backup saved to $BK"
else
  log "backup already exists at $BK — keeping it"
fi

cp "$PKG_DIR/files/host.js" "$PKG_DIR/files/server.js" "$PKG_DIR/files/host.meta.json" "$PKG_DIR/files/server.meta.json" "$INST/"
grep -q '_cognition.ai/compaction' "$INST/host.js" || fail "copy verification failed"
log "files installed"

if bb plugin reload provider-acp >/dev/null 2>&1; then
  log "provider-acp reloaded — patch is live for new threads"
else
  log "WARNING: bb plugin reload failed; reload manually or restart bb"
fi
log "done"
