# Watchdog: automatic patch recovery after bb updates

`watchdog.sh` is designed to run on a schedule (systemd user timer or cron, every
15 minutes is fine). It is silent when healthy.

Logic:

1. If the installed `provider-acp` already contains the vendor-compaction marker —
   either because the patch is applied or because upstream merged the fix — exit.
2. If bb is still `0.50.1` but the patch was wiped (reinstall without version change):
   re-apply the bundled artifacts and reload the plugin.
3. If bb is a different version: run `rebuild.sh <version>` — clone the upstream
   release tag `desktop-v<version>`, cherry-pick the vendor dialect commit from
   `kamenkadmitry/bb`, build the bundled plugin, verify sdkVersion matches the
   install, copy artifacts, reload. Requires network, node, pnpm and a few minutes.
4. Every recovery path posts a status message to the bb thread whose id is stored
   in `.notify-thread-id`. Rebuild failures are reported there too — they mean
   upstream drifted and the patch needs manual rebasing.

## systemd user setup

```bash
mkdir -p ~/.config/systemd/user
cat > ~/.config/systemd/user/bb-patch-watchdog.service <<UNIT
[Unit]
Description=bb ACP compaction patch watchdog
[Service]
Type=oneshot
ExecStart=%h/src/bb-acp-compaction-patch/watchdog.sh
UNIT
cat > ~/.config/systemd/user/bb-patch-watchdog.timer <<UNIT
[Unit]
Description=Run bb ACP compaction patch watchdog periodically
[Timer]
OnBootSec=3min
OnUnitActiveSec=15min
Persistent=true
[Install]
WantedBy=timers.target
UNIT
systemctl --user daemon-reload
systemctl --user enable --now bb-patch-watchdog.timer
loginctl enable-linger "$USER"   # survive logout/reboot without a session
```

Adjust `ExecStart` to wherever the repo is cloned. Logs:
`~/.local/state/bb-acp-patch-watchdog/watchdog.log`.
