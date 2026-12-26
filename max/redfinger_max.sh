#!/system/bin/sh
ROOT=/data/local/tmp/redfinger_max
[ "$(id -u)" = 0 ] || { echo 'Run using the existing root bridge or su.'; exit 1; }
. "$ROOT/common.sh"
case "${1:---apply}" in
  --audit) exec sh "$ROOT/audit.sh";;
  --apply|--reapply) ;;
  *) echo 'Usage: redfinger_max.sh --audit|--apply|--reapply'; exit 2;;
esac
exec 9> "$ROOT/run/apply.lock"
flock -n 9 || exit 0
[ -e "$ROOT/backup/initial.saved" ] || { log 'FAIL audit required before apply'; exit 1; }
discover
# Explicit guest app list. Never touch provider agents, WebView, root, networking,
# input methods, package installation, the launcher, or game/Termux data.
for pkg in $(pm list packages | sed 's/^package://' | grep '^com.google.' | grep -v -E '^com.google.android.(webview|trichromelibrary|networkstack|permissioncontroller|inputmethod)($|\.)') com.android.vending com.android.chrome com.android.quicksearchbox com.android.email com.android.calendar com.android.contacts com.android.gallery3d com.android.music com.android.printspooler com.android.dreams.basic skynet.cputhrottlingtest; do
  if [ -e "$ROOT/keep-google-core" ]; then
    case "$pkg" in com.google.android.gms|com.google.android.gsf|com.google.android.gsf.login|com.android.vending) continue;; esac
  fi
  pm path "$pkg" >/dev/null 2>&1 || continue
  pm list packages -d | grep -Fxq "package:$pkg" && continue
  echo "$pkg" >> "$ROOT/backup/disabled-by-max.txt"
  pm disable-user --user 0 "$pkg" >> "$ROOT/changes.log" 2>&1
  if pm list packages -d | grep -Fxq "package:$pkg"; then log "PASS disabled $pkg"; else log "FAIL disable $pkg"; fi
done
for service in statsd incidentd traced traced_probes traced_kprobes perfetto iorapd logcatd dumpstate bugreport sysstatd; do
  state=$(getprop init.svc.$service)
  [ -n "$state" ] || { log "UNSUPPORTED service $service absent"; continue; }
  [ -e "$ROOT/backup/service.$service" ] || echo "$state" > "$ROOT/backup/service.$service"
  stop "$service" 2>> "$ROOT/changes.log"
  log "READBACK service $service=$(getprop init.svc.$service)"
done
# Keep a small crash log through validation instead of disabling evidence gathering.
log 'UNCHANGED logd: retained for crash/ANR diagnosis during soak'
setting global window_animation_scale 0
setting global transition_animation_scale 0
setting global animator_duration_scale 0
setting global stay_on_while_plugged_in 3
setting global app_standby_enabled 0
setting global wifi_sleep_policy 2
setting global wifi_scan_always_enabled 0
setting global ble_scan_always_enabled 0
setting global captive_portal_mode 0
setting global captive_portal_detection_enabled 0
setting system peak_refresh_rate 30.0
setting system min_refresh_rate 30.0
[ -e "$ROOT/backup/deviceidle-status" ] || dumpsys deviceidle enabled > "$ROOT/backup/deviceidle-status"
dumpsys deviceidle disable >> "$ROOT/changes.log" 2>&1
log "READBACK deviceidle=$(dumpsys deviceidle enabled)"
old=$(settings get global activity_manager_constants)
case "$old" in null|'') constants='';; *) constants="$old,";; esac
case ",$old," in *,background_settle_time=*) ;; *) setting global activity_manager_constants "${constants}background_settle_time=300000";; esac
for pkg in com.termux com.termux.boot com.tailscale.ipn dev.kohau.cloudcontrol; do allow "$pkg"; done
while IFS= read -r pkg; do [ -n "$pkg" ] && allow "$pkg"; done < "$ROOT/clones.conf"
for group in foreground top-app; do
  node=/dev/cpuset/$group/cpuset.cpus
  [ -e "$ROOT/backup/cpuset.$group" ] || cat "$node" > "$ROOT/backup/cpuset.$group"
  echo "4-7" > "\$node" 2>> "$ROOT/changes.log"
  log "READBACK cpuset $group=$(cat /dev/cpuset/$group/cpuset.effective_cpus)"
done
current_size=$(wm size | tail -1 | sed 's/.*size: //')
current_density=$(wm density | tail -1 | sed 's/.*density: //')
[ "$current_size" = "$TARGET_SIZE" ] || wm size "$TARGET_SIZE" >> "$ROOT/changes.log" 2>&1
[ "$current_density" = "$TARGET_DENSITY" ] || wm density "$TARGET_DENSITY" >> "$ROOT/changes.log" 2>&1
log "READBACK $(wm size) $(wm density)"
for process in $(pidof com.termux); do protect "$process" -900; done
am startservice --user 0 -a com.termux.service_wake_lock com.termux/com.termux.app.TermuxService >> "$ROOT/changes.log" 2>&1
# Host/global controls are not written from this LXC guest. Visibility/writability
# is not proof of ownership or namespace isolation.
log 'NOT_APPLIED host-backed VM/sysctl/swap/LMK/CPU/GPU clocks/thermal/hotplug/I-O: guest isolation not established'
log 'NOT_APPLIED ART heap/read-only props: existing native Roblox processes do not consume new zygote props'
log 'NOT_APPLIED cache deletion: no storage pressure; keep warm assets and crash evidence'
log 'APPLY_COMPLETE'
