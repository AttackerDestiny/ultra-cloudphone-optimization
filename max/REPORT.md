# Phone14 live tuning report

Target: SM-N986N / phone14, Android 10 / SDK 29, arm64-v8a, root uid 0. Initial audit: 2026-12-26 11:40 local device time. The existing authorized Cloudphone stdio bridge supplied `cloudphone_status`, `cloudphone_shell`, `cloudphone_files`, `cloudphone_screenshot`, and `cloudphone_reboot`. No Cloudphone tools were directly registered in this chat; the existing bridge was called locally using its saved phone14 profile. Connection credentials remain private and are not in this repository.

## Before additional tuning

| Metric | Observed value |
| --- | --- |
| RAM total | 15,564,800 KiB, about 14.84 GiB |
| Available RAM, inventory sample | 4,061,280 KiB, about 3.87 GiB |
| Swap total | 16,777,212 KiB |
| Swap used, inventory sample | 8,304,108 KiB |
| CPU online | 0–7 |
| CPU governors | performance on policies 0, 4, 6 |
| CPU load average | 36.15 / 34.47 / 30.98 |
| CPU idle, one top sample | 14% out of an aggregate 800%, about 1.75% normalized |
| CPU pressure avg10 | 81.93% |
| Peak observed sensor | 51.769 C |
| Storage /data | 182 GiB total, 159 GiB available |
| Clone availability | all ten processes present |
| Avoidable load | CPU Throttling Test present and consuming CPU |

The short valid baseline window was 2.980 seconds. These are compositor presentations per second, **not independently measured game FPS**:

| Clone | Baseline presentation rate |
| --- | ---: |
| premium.nokaA | 9.73 |
| premium.nokaB | 10.74 |
| premium.nokaC | 11.74 |
| premium.nokaD | 11.07 |
| premium.nokaE | 14.09 |
| premium.nokaF | 7.05 |
| premium.nokaG | 10.74 |
| premium.nokaH | 8.72 |
| premium.nokaI | 8.39 |
| premium.nokaJ | 13.09 |

An earlier 11.270-second sample nearly exhausted the compositor's retained-frame buffer; the shorter window above is the reported baseline. No sustained baseline soak was captured before changing the phone, so a controlled before/after performance improvement is not established.

## Executed and read back

- Saved original props, settings, package lists/enablement, Doze state, display, services, app-ops, and process priorities under `/data/local/tmp/redfinger_max/backup` before corresponding writes.
- Disabled selected guest Google/AOSP apps and CPU Throttling Test. No APK, account, game data, or system partition deletion. The initially included Google keyboard was immediately re-enabled and excluded from later passes. Actual touched package list is in `backup/disabled-by-max.txt`; disabled state is independently available through `pm list packages -d`.
- Stopped statsd, incidentd, logcatd and traced_kprobes, with stopped state verified. Missing named daemons were logged as unsupported. logd retained for crash evidence.
- Maintained Termux/clone app-ops and whitelist, active standby bucket 10, disabled guest Doze/App Standby, disabled system animations, reduced scanning/captive-portal work, retained Wi-Fi sleep policy 2, and requested physical refresh 30 Hz.
- Retained guest foreground/top-app CPU eligibility 0–7. Existing performance CPU governors were not changed.
- Protected Termux and the supervision processes at oom_score_adj=-900; clones get moderate ordered protection while sufficient RAM remains, with protection relaxed under pressure. No kernel/system process adjustment.
- Installed independent root watchdog, clone supervisor, boot entry, verification script, and a 24-hour sample recorder. Single-instance locks use the existing Termux flock implementation under bash, after Android mksh descriptor inheritance failed in a live probe.

## Rejected experiments and failures

- 540x960/density108 clipped fixed farm window tiles. It also coincided with apps leaving their native game views. Reverted to 720x1280/density144; lower resolution is not counted as a successful change.
- A speed-filter ART compilation experiment was stopped after observing packed Noka native-loader failures. The same error existed in earlier crash logs (including 11:08 and 11:28), so causation is not established. All ten packages were subsequently compiled with the verify filter, each returning Success. Neither speed improvement nor full repair of the packer's loader is claimed.
- During deployment, process replacement events occurred and were logged. Process presence alone does not mean the clone is logged in, in a server, or successfully farming.
- Uploading a script over an actively running file produced a transient parse error; controller uploads were changed to temporary-file-plus-rename. The final uploaded scripts passed bash syntax checks on the actual device.
- Host-backed VM sysctls, swap/zram, LMK, CPU/GPU clocks, thermal mitigation, hotplug, I/O and TCP kernel tunables were not changed because guest isolation was not established. ART heap/zygote props, asset/cache purges and system remount/deletion were not applied. These are explicitly incomplete items from the requested aggressive checklist, not claimed successes.

## Verification and soak status

Before the reboot test, `verify.sh` reported `FAILURES=0`: SDK, restored display, refresh request, Termux allowances/wake lock, watchdog/supervisor/monitor heartbeats, ten live clone processes, RAM threshold, temperature, boot-hook file and selected stopped daemons all passed. A sample at 11:54:16 showed 3258 MiB available and max sensor 51 C. This does not establish zero game crashes or sustained FPS.

The reboot was requested live at about 11:54–11:55 device time. Reconnection, post-reboot verification and soak results are recorded separately as they are observed. At this report revision, a completed one-hour or 24-hour stable farm is **not yet demonstrated**. The deployed recorder writes `soak/samples.csv`, per-clone presentation samples, replacement/launch events, and one-hour/24-hour milestones. Never infer an unobserved 24-hour result from an installed monitor.

Sources and operational details are linked in README.md. Raw live outputs and screenshots remain in the local workspace and on the device; no fabricated measurements or account screenshots are published here.
