#!/system/bin/sh
# Android mksh marks persistent high-numbered descriptors close-on-exec here.
# Use the installed Termux bash so flock descriptors survive child execution.
if [ -z "${BASH_VERSION:-}" ]; then
  exec /data/data/com.termux/files/usr/bin/bash "$0" "$@"
fi
ROOT=/data/local/tmp/redfinger_max
export PATH=/system/bin:/system/xbin:/vendor/bin:/data/data/com.termux/files/usr/bin
umask 077
mkdir -p "$ROOT/backup" "$ROOT/run" "$ROOT/audit" "$ROOT/soak"
. "$ROOT/config.env"
flock() { /data/data/com.termux/files/usr/bin/flock "$@"; }
log() {
  local file bytes
  file="$ROOT/${LOG_NAME:-changes.log}"
  bytes=0
  [ -f "$file" ] && bytes=$(wc -c < "$file")
  [ "${bytes:-0}" -gt "$((LOG_MAX_KB * 1024))" ] && mv "$file" "$file.1"
  echo "$(date '+%F %T') $*" >> "$file"
}
setting() {
  local ns key want file current actual
  ns=$1; key=$2; want=$3
  file="$ROOT/backup/setting.$ns.$key"
  [ -f "$file" ] || settings get "$ns" "$key" > "$file"
  current=$(settings get "$ns" "$key")
  [ "$current" = "$want" ] && return 0
  settings put "$ns" "$key" "$want" >> "$ROOT/changes.log" 2>&1
  actual=$(settings get "$ns" "$key")
  if [ "$actual" = "$want" ]; then log "PASS setting $ns $key=$actual"; else log "FAIL setting $ns $key=$actual wanted=$want"; fi
}
discover() {
  [ -s "$ROOT/clones.conf" ] && return 0
  cmd package query-activities --brief --components -a android.intent.action.MAIN -c android.intent.category.LAUNCHER |
    grep '/com.roblox.client' | cut -d/ -f1 | sort -u > "$ROOT/clones.conf"
  log "DISCOVERY $(wc -l < "$ROOT/clones.conf") clones by launcher activity class"
}
live_pid() {
  local process state
  for process in $(pidof "$1"); do
    state=$(awk '/^State:/ {print $2}' /proc/$process/status 2>/dev/null)
    case "$state" in ''|Z|X) ;; *) echo "$process"; return 0;; esac
  done
  return 1
}
alive_script() {
  local file name
  file=$1; name=$2
  p=$(cat "$file" 2>/dev/null)
  case "$p" in ''|*[!0-9]*) return 1;; esac
  ps -A -o PID,ARGS | awk -v pid="$p" -v script="$ROOT/$name" '$1==pid && index($0,script) {found=1} END {exit !found}'
}
allow() {
  local pkg file op readback
  pkg=$1
  file="$ROOT/backup/package.$pkg"
  if [ ! -f "$file.saved" ]; then
    dumpsys deviceidle whitelist | grep -F ",$pkg," > "$file.white"
    am get-standby-bucket "$pkg" > "$file.bucket" 2>/dev/null
    for op in RUN_IN_BACKGROUND RUN_ANY_IN_BACKGROUND; do cmd appops get "$pkg" "$op" > "$file.$op" 2>/dev/null; done
    touch "$file.saved"
  fi
  dumpsys deviceidle whitelist +"$pkg" >> "$ROOT/changes.log" 2>&1
  am set-standby-bucket "$pkg" active >> "$ROOT/changes.log" 2>&1
  for op in RUN_IN_BACKGROUND RUN_ANY_IN_BACKGROUND; do cmd appops set "$pkg" "$op" allow >> "$ROOT/changes.log" 2>&1; done
  readback=$(am get-standby-bucket "$pkg")
  log "READBACK $pkg bucket=$readback ops=$(cmd appops get "$pkg" RUN_IN_BACKGROUND) / $(cmd appops get "$pkg" RUN_ANY_IN_BACKGROUND)"
}
protect() {
  local process want stamp file current
  process=$1; want=$2
  stamp=$(awk '{print $22}' /proc/$process/stat 2>/dev/null)
  [ -n "$stamp" ] || return 0
  file="$ROOT/backup/oom.$process.$stamp"
  [ -f "$file" ] || cat /proc/$process/oom_score_adj > "$file" 2>/dev/null
  current=$(cat /proc/$process/oom_score_adj 2>/dev/null)
  case "$current" in ''|*[!0-9-]*) return 0;; esac
  [ "$current" -gt "$want" ] && echo "$want" > /proc/$process/oom_score_adj 2>/dev/null
  return 0
}
temperature() {
  local max zone value
  max=0
  for zone in /sys/class/thermal/thermal_zone*/temp; do
    value=$(cat "$zone" 2>/dev/null)
    case "$value" in ''|*[!0-9]*) continue;; esac
    [ "$value" -gt "$max" ] && max=$value
  done
  echo "$((max / 1000))"
}
available_mb() { awk '/MemAvailable:/ {print int($2/1024)}' /proc/meminfo; }
