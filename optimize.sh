#!/system/bin/sh
# Android 10+ guest-level maintenance. No shared-kernel or game-file tuning.
STATE=/data/local/tmp/ultra-cloudphone-optimization
SELF=/data/data/com.termux/files/home/.local/share/ultra-cloudphone-optimization/optimize.sh
SU=$(command -v su 2>/dev/null)
export PATH=/system/bin:/system/xbin:/vendor/bin:/sbin:/debug_ramdisk

root_required() {
  [ "$(id -u)" = 0 ] && return
  [ -n "$SU" ] || { echo 'Root (su) is required.'; exit 1; }
  exec "$SU" -c "/system/bin/sh '$SELF' '${1:-status}'"
}
alive() {
  p=$(cat "$STATE/pid" 2>/dev/null)
  case "$p" in ''|*[!0-9]*) return 1;; esac
  ps -A -o PID,ARGS | awk -v pid="$p" -v script="$SELF daemon" '$1==pid && index($0,script) {found=1} END {exit !found}'
}
log() { echo "$(date '+%F %T') $*" >> "$STATE/optimizer.log"; }
snapshot_package() {
  package=$1
  [ -e "$STATE/original/$package.saved" ] && return
  dumpsys deviceidle whitelist | grep -F ",$package," > "$STATE/original/$package.whitelist"
  am get-standby-bucket "$package" > "$STATE/original/$package.bucket" 2>/dev/null
  for op in RUN_IN_BACKGROUND RUN_ANY_IN_BACKGROUND; do
    cmd appops get "$package" "$op" > "$STATE/original/$package.$op" 2>/dev/null
  done
  touch "$STATE/original/$package.saved"
}
allow_package() {
  package=$1
  snapshot_package "$package"
  dumpsys deviceidle whitelist +"$package" >> "$STATE/optimizer.log" 2>&1
  am set-standby-bucket "$package" active >> "$STATE/optimizer.log" 2>&1
  for op in RUN_IN_BACKGROUND RUN_ANY_IN_BACKGROUND; do
    cmd appops set "$package" "$op" allow >> "$STATE/optimizer.log" 2>&1
  done
}
priority() {
  for process in $(pidof com.termux); do
    stamp=$(awk '{print $22}' "/proc/$process/stat" 2>/dev/null)
    [ -n "$stamp" ] || continue
    file="$STATE/original/oom.$process.$stamp"
    [ -e "$file" ] || cat "/proc/$process/oom_score_adj" > "$file"
    old=$(cat "/proc/$process/oom_score_adj" 2>/dev/null)
    case "$old" in ''|*[!0-9-]*) continue;; esac
    [ "$old" -gt -500 ] && echo -500 > "/proc/$process/oom_score_adj"
  done
}
refresh_packages() {
  pm list packages | sed 's/^package://' | grep -E '^(com\.termux(\.boot)?|com\.tailscale\.ipn|dev\.kohau\.cloudcontrol|com\.roblox\.[A-Za-z0-9_.]+|premium\.noka[A-Za-z0-9_]+)$' > "$STATE/discovered.conf"
  { cat "$STATE/discovered.conf"; cat "$STATE/packages.conf" 2>/dev/null; } | sort -u > "$STATE/active.conf"
  while IFS= read -r package; do
    case "$package" in ''|\#*|*[!A-Za-z0-9._]*) continue;; esac
    pm path "$package" >/dev/null 2>&1 || continue
    allow_package "$package"
  done < "$STATE/active.conf"
}
performance_apply() {
  [ -e "$STATE/performance.enabled" ] || return 0
  online=$(cat /sys/devices/system/cpu/online 2>/dev/null)
  case "$online" in ''|*[!0-9,-]*) return 0;; esac
  for group in foreground top-app; do
    node=/dev/cpuset/$group/cpuset.cpus
    [ -w "$node" ] || continue
    [ -e "$STATE/original/cpuset.$group" ] || cat "$node" > "$STATE/original/cpuset.$group"
    echo "$online" > "$node" 2>> "$STATE/optimizer.log"
  done
  # Enable only on devices advertising an actual 30 Hz physical mode.
  if dumpsys display | grep -q 'fps=30.0'; then
    for key in peak_refresh_rate min_refresh_rate; do
      [ -e "$STATE/original/display.$key" ] || settings get system "$key" > "$STATE/original/display.$key"
      settings put system "$key" 30.0
    done
  fi
}
performance_restore() {
  restore_failed=0
  rm -f "$STATE/performance.enabled"
  for group in foreground top-app; do
    file="$STATE/original/cpuset.$group"
    if [ -s "$file" ]; then
      cat "$file" > /dev/cpuset/$group/cpuset.cpus || restore_failed=1
    fi
  done
  for key in peak_refresh_rate min_refresh_rate; do
    file="$STATE/original/display.$key"
    [ -f "$file" ] || continue
    value=$(cat "$file")
    if [ "$value" = null ]; then
      settings delete system "$key" || restore_failed=1
    else
      settings put system "$key" "$value" || restore_failed=1
    fi
  done
  return "$restore_failed"
}
daemon() {
  if ! mkdir "$STATE/lock" 2>/dev/null; then
    alive && exit 0
    rmdir "$STATE/lock" 2>/dev/null || exit 1
    mkdir "$STATE/lock" || exit 1
  fi
  echo $$ > "$STATE/pid"
  trap 'rm -f "$STATE/pid"; rmdir "$STATE/lock" 2>/dev/null' EXIT
  trap 'exit 0' TERM INT
  log 'Started; interval=60s, background refresh=300s'
  tick=0
  while [ ! -e "$STATE/stop" ]; do
    size=$(wc -c < "$STATE/optimizer.log" 2>/dev/null)
    [ "${size:-0}" -gt 1048576 ] && mv "$STATE/optimizer.log" "$STATE/optimizer.log.1"
    if ! dumpsys power | grep -qi 'termux:service-wakelock'; then
      am startservice --user 0 -a com.termux.service_wake_lock com.termux/com.termux.app.TermuxService >> "$STATE/optimizer.log" 2>&1
    fi
    priority
    if [ "$tick" -eq 0 ]; then refresh_packages; performance_apply; fi
    tick=$(( (tick + 1) % 5 ))
    date +%s > "$STATE/heartbeat"
    available=$(awk '/MemAvailable/ {print int($2/1024)}' /proc/meminfo)
    log "heartbeat available_mb=$available"
    sleep 60
  done
}
stop() {
  touch "$STATE/stop"
  if alive; then
    kill "$p"
    # Android sh can defer TERM while waiting for its interval sleep.
    for child in $(ps -A -o PID,PPID,NAME | awk -v parent="$p" '$2 == parent && $3 == "sleep" {print $1}'); do
      [ "$(cat /proc/$child/comm 2>/dev/null)" = sleep ] && kill "$child" 2>/dev/null
    done
    count=0
    while alive && [ "$count" -lt 5 ]; do sleep 1; count=$((count + 1)); done
    if alive; then echo 'Daemon is still stopping; retry shortly.'; return 1; fi
  fi
  return 0
}
rollback() {
  stop || return 1
  failed=0
  performance_restore || failed=1
  for saved in "$STATE"/original/*.saved; do
    [ -f "$saved" ] || continue
    package=${saved##*/}; package=${package%.saved}
    [ -s "$STATE/original/$package.whitelist" ] || dumpsys deviceidle whitelist -"$package" || failed=1
    bucket=$(cat "$STATE/original/$package.bucket")
    case "$bucket" in ''|*[!0-9]*) ;; *) am set-standby-bucket "$package" "$bucket" || failed=1;; esac
    for op in RUN_IN_BACKGROUND RUN_ANY_IN_BACKGROUND; do
      mode=$(sed -n "s/^$op: *\([a-z]*\).*/\1/p" "$STATE/original/$package.$op" | head -1)
      case "$mode" in allow|ignore|deny|foreground|default) ;; *) mode=default;; esac
      cmd appops set "$package" "$op" "$mode" || failed=1
    done
  done
  for file in "$STATE"/original/oom.*; do
    [ -f "$file" ] || continue
    key=${file##*/oom.}; process=${key%%.*}; stamp=${key#*.}
    if [ "$(awk '{print $22}' /proc/$process/stat 2>/dev/null)" = "$stamp" ]; then
      cat "$file" > /proc/$process/oom_score_adj || failed=1
    fi
  done
  if [ -e "$STATE/release-wake-on-rollback" ]; then
    am startservice --user 0 -a com.termux.service_wake_unlock com.termux/com.termux.app.TermuxService || failed=1
  fi
  if [ "$failed" != 0 ]; then echo 'Some settings could not be restored; snapshots retained. Retry with root.'; return 1; fi
  echo 'Restored saved background allowances and process priorities. Boot hook respects stop marker.'
}
root_required "${1:-status}"
umask 077
mkdir -p "$STATE/original"
case "${1:-status}" in
  start)
    alive && { echo "Already running: $p"; exit 0; }
    if [ ! -e "$STATE/wake-snapshot" ]; then
      dumpsys power | grep -qi 'termux:service-wakelock' || touch "$STATE/release-wake-on-rollback"
      touch "$STATE/wake-snapshot"
    fi
    rm -f "$STATE/stop"
    setsid nohup /system/bin/sh "$SELF" daemon >> "$STATE/launcher.log" 2>&1 </dev/null &
    count=0
    while ! alive && [ "$count" -lt 5 ]; do sleep 1; count=$((count + 1)); done
    if alive; then
      echo "Optimizer started: pid=$p"
    else
      echo 'Startup failed. Launcher output:'
      cat "$STATE/launcher.log"
      exit 1
    fi;;
  boot) [ -e "$STATE/stop" ] || /system/bin/sh "$SELF" start;;
  daemon) daemon;;
  stop) stop || exit 1; echo 'Stopped. Applied allowances remain; use rollback to restore.';;
  rollback) rollback;;
  performance-on) touch "$STATE/performance.enabled"; performance_apply; echo 'Performance profile enabled: online CPU set and supported 30 Hz display; maintained every five minutes.';;
  performance-off) performance_restore; echo 'Performance profile restored to saved values.';;
  status)
    if alive; then echo "RUNNING pid=$p"; else echo STOPPED; fi
    echo "Android SDK: $(getprop ro.build.version.sdk)"
    echo "Heartbeat: $(cat "$STATE/heartbeat" 2>/dev/null)"
    grep -E 'MemTotal|MemAvailable|SwapFree' /proc/meminfo
    dumpsys power | grep -i 'termux:service-wakelock'
    for process in $(pidof com.termux); do echo "Termux $process oom_score_adj=$(cat /proc/$process/oom_score_adj)"; done
    echo 'Maintained packages:'; cat "$STATE/active.conf" 2>/dev/null
    echo "Log: $STATE/optimizer.log";;
  *) echo 'Usage: ultra-optimize start|stop|status|rollback|performance-on|performance-off'; exit 2;;
esac
