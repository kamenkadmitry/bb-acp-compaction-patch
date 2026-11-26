# bb ACP compaction patch (Devin vendor dialect)

Pre-built patched `provider-acp` artifacts for bb **0.50.1** that surface Devin's
automatic context compaction as native compaction rows in the timeline.

Background: Devin's ACP agent emits vendor `_cognition.ai/compaction` notifications
instead of standard ACP `compaction_update`, so bb never shows compaction events and
the usage indicator drops without explanation. Details and wire captures:
[get-bb/bb#8260](https://github.com/get-bb/bb/issues/8260), fix PR:
[get-bb/bb#8261](https://github.com/get-bb/bb/pull/8261).

## Install

```bash
git clone https://github.com/kamenkadmitry/bb-acp-compaction-patch.git
cd bb-acp-compaction-patch && ./install.sh
```

The installer fails fast unless bb is exactly `0.50.1`, backs up the original
artifacts, copies the patched ones and reloads the plugin (no bb restart needed).
It is idempotent.

## Update after bb upgrade

A bb upgrade replaces the builtin plugin dist **and usually changes the artifact
format/version**, so the patch is both wiped and potentially incompatible.
After any bb update: check whether upstream merged PR #8261 (then uninstall the
patch and delete this repo). Otherwise wait for this repo to publish artifacts
rebuilt for the new bb version, then `git pull && ./install.sh`.

## Watchdog

See [WATCHDOG.md](WATCHDOG.md): a scheduled script that re-applies or
rebuilds the patch automatically after bb updates and reports to a bb thread.

## Uninstall

```bash
./uninstall.sh
```

## Layout

- `files/` — patched `host.js` / `server.js` + meta, built from get-bb/bb `desktop-v0.50.1`
  plus upstream commit `502cf5ae` and the vendor-dialect patch
- `install.sh` / `uninstall.sh` — apply / restore

License: MIT (derived from get-bb/bb, MIT).
