# Ultra Cloudphone Optimization

Continuous, reversible background maintenance for rooted Android cloud phones with standard Termux. Built for Android 10 and phone14 (SM-N986N). It does not promise higher FPS or overcome provider CPU limits.

Paste into Termux:

```sh
curl -fsSL https://raw.githubusercontent.com/AttackerDestiny/ultra-cloudphone-optimization/main/install.sh -o "$TMPDIR/ultra-install.sh" && bash "$TMPDIR/ultra-install.sh"
```

Grant the root prompt. Termux:Boot must be installed and opened once for reboot startup. Provider autostart/background controls must allow Termux and Termux:Boot. A shell command cannot grant Android root or bypass provider shutdowns.

The root daemon checks every 60 seconds: acquires Termux's partial wake lock if missing, protects its process with oom_score_adj=-500, records a heartbeat and available RAM. Every five minutes it reapplies Doze exemptions, active standby buckets, and background app-ops for Termux, Termux:Boot, Tailscale, Cloudphone Control, Roblox package names and premium.noka clones. Missing Termux services are started via the wake-lock intent. Your existing game automation remains responsible for restarting games and its own scripts.

```sh
ultra-optimize status
ultra-optimize stop
ultra-optimize start
ultra-optimize rollback
```

`stop` persists across reboot. `start` resumes. `rollback` stops maintenance and restores the originally captured package allowances and matching live process priorities. Wake lock is released only if absent at initial installation. Snapshots are kept under `/data/local/tmp/ultra-cloudphone-optimization/original`. Reinstall keeps those originals. Changes made by other tools after installation can be overwritten by rollback.

Add other clone package IDs, one per line, to `/data/local/tmp/ultra-cloudphone-optimization/packages.conf` as root. Package names are validated before use. Logs rotate at 1 MiB, retaining one prior file. The installer updates the code from this repository when rerun.

No kernel, LMK, swap, thermal, CPU-clock, game-file, account, VPN or DNS changes. No automatic game launch or force-stop. No phantom-process settings on Android 10. A wake lock and background allowances do not guarantee survival under memory exhaustion or host termination.

The installer stops the exact older phone14 watchdog under `/data/local/tmp/phone14-optimize/extended` if present, preserving its snapshots. Do not run that older tool's rollback while this one is running because they share some settings. Existing game automation and scripts remain in place.

The software is new; no long-duration soak or reboot test is claimed. Source is public and contains no device connection credentials.
