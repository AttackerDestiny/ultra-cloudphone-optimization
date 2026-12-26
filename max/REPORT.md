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

The reboot was requested live at about 11:54–11:55 device time. Boot ID changed from `7ab9a491-20c1-4686-824f-fb57a792cead` to `ea97f4e3-ef51-43c3-814e-696dcdd4b808`. Cloudphone Control reconnected and resumed root automatically. Termux's existing farm agent and the new watchdog/supervisor/monitor all started without operator action. Clone startup was not immediately stable: a verification at 11:57 found only one live clone, after an earlier transient ten-process sample. The supervisor and existing farm agent performed retries.

Google core (GMS, GSF, GSF login and Play Store) was re-enabled at 11:57:38 as a compatibility recovery, with a persistent exclusion flag. This does not establish those packages as the native-loader failure's cause. At 12:01:10, all ten clone processes were present and verification returned `FAILURES=0`; the 12:01 screenshot showed five clones in-game, one loading, and four on the Roblox home screen. That snapshot is **not** a fully recovered ten-game farm. The latest available-RAM check was 2707 MiB and max sensor 49 C.

At this report revision, a completed one-hour or 24-hour stable farm is **not yet demonstrated**. The deployed recorder writes `soak/samples.csv`, per-clone presentation samples, replacement/launch events, and one-hour/24-hour milestones. Never infer an unobserved 24-hour result from an installed monitor.

## Recovery follow-up through 12:13

At 12:08, screenshots showed nine clones in-game and G still on Roblox Home. G was manually force-stopped at 12:08:34; the supervisor relaunched it and recorded the resulting identity change. It remained on Home, so a normal public Bee Swarm game-launch intent was sent at 12:11:40. The public place was verified against the [official Roblox page](https://www.roblox.com/games/1537690962/Bee-Swarm-Simulator). No private server link or account credential was copied.

At 12:13, a screenshot showed nine clones in-game and G at a **human-verification prompt**. That prompt requires the operator to complete it manually; no automated interaction with it was performed. Ten processes alive therefore does not mean ten active farms. The requested full ten-clone zero-intervention soak remains blocked until G's verification is completed. Both manual recovery actions are in `soak/manual-interventions.csv`.

The 12:10:56 guest verification again returned `FAILURES=0` for its OS/process invariants. Available RAM was 2453 MiB and peak temperature 51 C. Sampled process availability stayed at ten after the startup-recovery phase; this is not an authentication/gameplay check. The latest displayed monitor row at elapsed 990 seconds recorded 2259 MiB available, 5125 MiB swap used, 52 C peak, ten processes and 4% normalized CPU idle. No claim of higher sustained game FPS is supported by these samples.

Sources and operational details are linked in README.md. Raw live outputs and screenshots remain in the local workspace and on the device; no fabricated measurements or account screenshots are published here.


## Partial observation capture (22.7 minutes after monitor start)

The raw sampled series is published in [evidence/partial-soak.csv](evidence/partial-soak.csv). This is a partial run, not a completed one-hour or 24-hour result.

| Metric | Observed |
| --- | --- |
| Sample count | 23 |
| Latest elapsed time | 1360 seconds |
| Clone processes, all recorded samples | 1–10 |
| Clone processes, samples from elapsed 305 seconds onward | 10–10 |
| Available RAM from elapsed 305 seconds onward | 2175–4158 MiB |
| Peak temperature, recorded samples | 52 C |
| Latest swap used | 5749 MiB |
| Latest normalized CPU idle | 3% |
| Recorded process identity replacements, including preboot history | 20 |
| Replacement count at first post-reboot sample | 11 |
| Delta since that first sample | 9 |

At the final visual recheck around 12:17, nine game views were visible and G's game window was absent. G's last attempted join had shown a human-verification prompt; no interaction with that prompt was automated. A user-requested retry was handled as a read-only screen/status recheck. A fully recovered ten-game farm was not verified. The ordinary OS/process verifier can pass while one account is not farming, so it is not the acceptance result for the full task.

The 24-hour device recorder, external watchdog and supervisor remain running. The local read-only observation helper was also launched for 60 minutes, but a completed one-hour measurement is not being claimed here. Captured milestones are elapsed-time markers, not proof of uninterrupted gameplay. Complete G's requested verification manually in the provider UI before evaluating a full ten-clone soak.
