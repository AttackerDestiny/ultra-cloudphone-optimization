# Phone14 farm deployment

This is the device-specific Android 10 profile deployed through the existing authorized Cloudphone bridge on SM-N986N / phone14. Files live under `/data/local/tmp/redfinger_max`. It is separate from the generic Termux installer. Generic installation does not silently enable this broader app-disabling profile on other phones; it preserves an already-installed max profile and avoids starting competing daemons.

## Files and startup

`audit.sh` captures initial props, settings, installed/disabled packages, thermal data, memory, CPU, services, and display state. `redfinger_max.sh --apply` performs the guest tuning and `--reapply` maintains it. `farm_supervisor.sh` checks clones every 20 seconds, launches missing clones with a 20-second stagger, holds launches under 1024 MiB available RAM or above 75 C, records process replacements, and assigns process priorities. `watchdog.sh` maintains the Termux wake lock and restarts the supervisor on a missing/stale heartbeat. `soak_monitor.sh` records 24 hours of samples and then exits while farm supervision continues. Scripts use the installed Termux bash and util-linux flock; this device's Android mksh did not pass its persistent descriptor to flock.

The root external watchdog runs independently of the Termux process after launch. It starts Termux's service through the observed `com.termux.service_wake_lock` intent. Existing automation under Termux remains responsible for joining the game and starting its own scripts; opening a Roblox launcher is not proof of an in-game session.

Game login, server access and human-verification prompts still require normal operator action when requested by Roblox. During live recovery clone G displayed such a prompt; it was left untouched. OS optimization cannot establish a ten-game farming session while one account is blocked by that prompt.

Boot entry: `/data/data/com.termux/files/home/.termux/boot/01-redfinger-max.sh`. The existing Termux:Boot package was already installed and activated. The old `00-ultra-cloudphone.sh` respects its stop marker; existing `abcd.sh` farm automation is preserved. The old optimizer's originals remain under its prior directory. No Magisk binary or service.d support was found, so no unproven init/Magisk path is installed.

`config.env` holds thresholds. `clones.conf` is discovered from launcher components containing the actual Roblox activity class, not from clone package prefixes. Review the generated list when installing different clones.

## Live verification and evidence

The bridge operator can run the following root-side checks; ordinary operation requires no Termux commands:

```sh
sh /data/local/tmp/redfinger_max/verify.sh
cat /data/local/tmp/redfinger_max/soak/samples.csv
tail /data/local/tmp/redfinger_max/supervisor.log
```

`verify.sh` tests process availability, not game login or server state. Surface presentation measurements are in `soak/*/frames.csv`. `gfxinfo` failed on the native game view during inventory; do not present UI frame statistics as game FPS. `measure.sh` counts newly observed compositor presentation timestamps during a short window. Buffer saturation is labelled a lower bound; no new timestamps are reported as unavailable, not zero game FPS. This is not a simulation tick rate or a guarantee of continuous activity. Android's [rendering guidance](https://developer.android.com/topic/performance/vitals/render) distinguishes View UI metrics from OpenGL/native rendering.

## Tuning decisions

Unused guest Google apps and selected AOSP apps are disabled for user 0, not deleted. Google core (GMS, GSF, GSF login and Play Store) was re-enabled as a compatibility recovery after post-reboot clone failures; the persistent `keep-google-core` flag excludes those packages from later passes. Input methods, WebView, provider agents, root, package management, the launcher, Tailscale, Cloudphone Control, Termux, and games are preserved. An initially included Google keyboard was immediately re-enabled and excluded from subsequent passes. `backup/disabled-by-max.txt` records actual touched packages, including ones later re-enabled; `pm list packages -d` gives final disabled state. `backup/packages.txt` is the pre-change list.

statsd, incidentd, persistent logcatd, and available tracing services are stopped and re-stopped by the watchdog apply pass. logd remains available to diagnose crashes throughout the soak. App Standby and Doze are disabled within the guest, app-ops and whitelists are maintained, and display refresh is requested at 30 Hz. The existing foreground/top-app guest CPU set includes all eight online CPUs.

The 540x960/density108 experiment clipped the farm's fixed pixel tiles and returned the apps to their home screens. It was rejected and restored to 720x1280/density144. Resolution reduction is not claimed as a successful optimization.

CPU governors were already performance. The guest exposes host-backed swap, GPU, CPU and thermal nodes. Visibility and write permission do not establish tenant isolation, so host VM sysctls, swap/zram reconfiguration, LMK thresholds, clocks, thermal shutdown/throttling, hotplug, I/O scheduling, and TCP sysctls are not changed. [AOSP thermal mitigation](https://source.android.com/docs/core/power/thermal-mitigation) describes the protections retained here. No ART heap property changes or asset/cache deletion: native game memory is not fixed by increasing the Java heap, and disk has ample space. A `speed` ART compilation experiment coincided with packed-clone native-loader crashes. It was stopped and the clones were returned to the `verify` filter using `compile.sh`. Outputs remain in `audit/dexopt*.txt`. No compilation speedup is claimed.

## Rollback and removal

Press **Ctrl+C** to get a prompt if another command is occupying it. Ctrl+C alone does not stop these background processes. The repository's copy-paste uninstaller detects this profile and restores it before removing the generic installation. It keeps game accounts/data and existing farm automation.

Root-side profile rollback:

```sh
sh /data/local/tmp/redfinger_max/rollback.sh
```

Rollback stops the profile's processes, restores saved guest settings, package enablement, relevant service states, display, CPU sets, live matching process priorities, and removes its boot hook. It leaves the earlier optimizer stopped to avoid competing writers. ART compilation remains as normal Android compiled code; no game data is removed. Snapshots and logs remain until uninstall. Restore one disabled package with `pm enable --user 0 PACKAGE`, using its exact ID in the saved package list. No packages were removed from /system.

## Farm and recovery

In each Roblox clone: open Roblox's menu, Settings, set Graphics Mode to Manual and Graphics Quality to 1; choose an available frame limit appropriate to farming and enable Performance Stats for a direct in-game reading. UI/FPS options depend on that client. No per-game config files or account credentials are modified by these scripts.

No matching provider background/auto-clean panel was connected for inspection, so exact version-specific whitelist clicks are not claimed. Android guest allowances and the activated Termux:Boot receiver are configured live. Provider settings remain outside the guest's control.

If the guest becomes unreachable, use the provider's own control panel. Redfinger's [official Android guide](https://www.cloudemulator.net/userbook/android/reboot-reset-rename-redfinger-android.htm) documents upper-right Settings, then Reboot; Erase all data resets the guest and deletes all cloud-phone data. No factory reset is performed by these scripts. When a vendor node or partition blocks a write, the log records the actual error; root does not grant control over the provider's host.
