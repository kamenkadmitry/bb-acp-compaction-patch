#!/usr/bin/env bash
set -euo pipefail
INST=""
for root in "$(npm root -g 2>/dev/null)" "$HOME/.local/lib/node_modules" /usr/local/lib/node_modules /usr/lib/node_modules; do
  [ -n "$root" ] || continue
  cand="$root/bb-app/server/dist/builtin-plugins/provider-acp/dist"
  if [ -f "$cand/host.js" ]; then INST="$cand"; break; fi
done
[ -n "$INST" ] || { echo "[unpatch] ERROR: provider-acp dist not found" >&2; exit 1; }
BK="$INST/.pre-compaction-patch-backup"
[ -d "$BK" ] || { echo "[unpatch] ERROR: no backup at $BK" >&2; exit 1; }
cp "$BK/host.js" "$BK/server.js" "$BK/host.meta.json" "$BK/server.meta.json" "$INST/"
bb plugin reload provider-acp >/dev/null 2>&1 || true
echo "[unpatch] original files restored"
