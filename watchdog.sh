#!/usr/bin/env bash
set -euo pipefail

# bb ACP compaction patch watchdog.
# Silent when the installed provider-acp already handles vendor compaction.
# Restores or rebuilds the patch after bb updates and notifies the bb thread.

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
STATE_DIR="$HOME/.local/state/bb-acp-patch-watchdog"
LOG_FILE="$STATE_DIR/watchdog.log"
NOTIFY_THREAD_FILE="$REPO_DIR/.notify-thread-id"
MARKER='_cognition.ai/compaction'

mkdir -p "$STATE_DIR"
export PATH="$HOME/.local/pnpm-shim:$HOME/.local/bin:/usr/local/bin:/usr/bin:/bin"

log() { printf '%s %s\n' "$(date -Is)" "$*" >> "$LOG_FILE"; }
fail() { log "ERROR: $*"; exit 1; }

find_dist() {
  local root cand
  for root in "$(npm root -g 2>/dev/null || true)" "$HOME/.local/lib/node_modules" /usr/local/lib/node_modules /usr/lib/node_modules; do
    [ -n "$root" ] || continue
    cand="$root/bb-app/server/dist/builtin-plugins/provider-acp/dist"
    if [ -f "$cand/host.js" ]; then printf '%s' "$cand"; return 0; fi
  done
  return 1
}

notify() {
  local msg="$1"
  log "notify: $msg"
  if [ -f "$NOTIFY_THREAD_FILE" ]; then
    local tid
    tid="$(tr -d '[:space:]' < "$NOTIFY_THREAD_FILE")"
    timeout 60 bb thread tell "$tid" "$msg" >/dev/null 2>&1 || log "WARN: bb thread tell failed"
  fi
}

INST="$(find_dist || true)"
[ -n "${INST:-}" ] || fail "provider-acp dist not found"

if grep -q "$MARKER" "$INST/host.js" 2>/dev/null; then
  exit 0
fi

BB_VERSION="$(bb --version 2>/dev/null | head -1 | tr -d '[:space:]')"
log "patch absent, bb version $BB_VERSION — starting recovery"

if [ "$BB_VERSION" = "0.50.1" ]; then
  BK="$INST/.pre-compaction-patch-backup"
  if [ ! -d "$BK" ]; then
    mkdir -p "$BK"
    cp "$INST/host.js" "$INST/server.js" "$INST/host.meta.json" "$INST/server.meta.json" "$BK/"
  fi
  cp "$REPO_DIR/files/host.js" "$REPO_DIR/files/server.js" "$REPO_DIR/files/host.meta.json" "$REPO_DIR/files/server.meta.json" "$INST/"
  grep -q "$MARKER" "$INST/host.js" || fail "copy verification failed"
  timeout 60 bb plugin reload provider-acp >/dev/null 2>&1 || log "WARN: plugin reload failed"
  notify "bb-patch-watchdog: bb was reinstalled/updated without version change; compaction patch re-applied to provider-acp (bb $BB_VERSION)."
  exit 0
fi

if "$REPO_DIR/rebuild.sh" "$BB_VERSION" >> "$LOG_FILE" 2>&1; then
  timeout 60 bb plugin reload provider-acp >/dev/null 2>&1 || log "WARN: plugin reload failed"
  notify "bb-patch-watchdog: bb updated to $BB_VERSION; compaction patch rebuilt from source and applied. If upstream has merged get-bb/bb#8261 by now, the patch can be retired."
else
  notify "bb-patch-watchdog: bb updated to $BB_VERSION and automatic patch rebuild FAILED — automatic compaction of Devin is invisible in bb again. Manual rebuild needed; see ~/.local/state/bb-acp-patch-watchdog/watchdog.log"
fi
