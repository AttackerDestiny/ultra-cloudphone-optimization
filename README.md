# Ultra Cloudphone Optimization

Continuous, reversible background maintenance for rooted Android cloud phones with standard Termux. Built for Android 10 and phone14 (SM-N986N). It does not promise higher FPS or overcome provider CPU limits.

Paste into Termux:

```sh
curl -fsSL https://raw.githubusercontent.com/AttackerDestiny/ultra-cloudphone-optimization/main/install.sh -o "$TMPDIR/ultra-install.sh" && bash "$TMPDIR/ultra-install.sh"
```

Grant the root prompt. Install Termux:Boot before running the installer; the installer opens it once to activate reboot startup. Provider autostart/background controls must allow Termux and Termux:Boot. A shell command cannot grant Android root or bypass provider shutdowns.

The installer automatically enables the sustained-farm profile and starts the background daemon. It starts again through Termux:Boot after reboot. No daily start or performance commands are needed. Repeating the installer updates the software while preserving saved original settings.

The root daemon checks every 60 seconds: acquires Termux's partial wake lock if missing, protects its process with oom_score_adj=-500, records a heartbeat and available RAM. Every five minutes it reapplies Doze exemptions, active standby buckets, and background app-ops for Termux, Termux:Boot, Tailscale, Cloudphone Control, Roblox package names and premium.noka clones. Missing Termux services are started via the wake-lock intent. Your existing game automation remains responsible for restarting games and its own scripts.

## Stop and uninstall

1. Press **CONTROL+C (Ctrl+C)** if a command is occupying the terminal, to return to a prompt. If the prompt is already visible, skip this step. **Ctrl+C alone does not stop this background optimizer.**
2. Paste this uninstaller command:

```sh
curl -fsSL https://raw.githubusercontent.com/AttackerDestiny/ultra-cloudphone-optimization/main/uninstall.sh -o "$TMPDIR/ultra-uninstall.sh" && bash "$TMPDIR/ultra-uninstall.sh"
```

The uninstaller stops the daemon, restores the settings it saved, removes its reboot hook, and deletes its own files. If stopping or restoration fails, it retains the code and snapshots so you can retry. Termux, Termux:Boot, game apps, game data, accounts, and existing farm automation are kept. It restores only its own saved baseline; tuning applied before installation is not undone. Settings changed by other tools after installation can be overwritten by restoration.

## Automatic maintenance

Add other clone package IDs, one per line, to `/data/local/tmp/ultra-cloudphone-optimization/packages.conf` as root. Package names are validated before use. Logs rotate at 1 MiB, retaining one prior file. The installer updates the code from this repository when rerun.

The sustained-farm profile is enabled automatically by the installer.

This expands the guest foreground/top-app CPU sets to the online CPUs and requests 30 Hz if the device advertises that mode. It saves originals and reapplies every five minutes. It can affect scheduling and UI smoothness of all guest foreground apps. Display refresh is not a guaranteed per-game FPS cap. Android display size and touch coordinates are unchanged. Uninstall restores saved values. Phone14 was live-verified to expand clone CPU eligibility from 4–7 to 0–7 and select physical display mode 2 (30 Hz). No FPS benchmark or long-session stability result is claimed.

No LMK, swap, thermal, CPU-clock, game-file, account, VPN or DNS changes. No automatic game launch or force-stop. No phantom-process settings on Android 10. A wake lock and background allowances do not guarantee survival under memory exhaustion or host termination.

The installer stops the exact older phone14 watchdog under `/data/local/tmp/phone14-optimize/extended` if present, preserving its snapshots. Do not run that older tool's rollback while this one is running because they share some settings. Existing game automation and scripts remain in place.

The software is new; no long-duration soak or reboot test is claimed. Source is public and contains no device connection credentials.
