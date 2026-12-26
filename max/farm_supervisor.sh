#!/system/bin/sh
. /data/local/tmp/redfinger_max/common.sh
LOG_NAME=supervisor.log
exec 9> "$ROOT/run/supervisor.lock"
flock -n 9 || exit 0
echo $$ > "$ROOT/run/supervisor.pid"
trap 'rm -f "$ROOT/run/supervisor.pid"' EXIT
trap 'exit 0' TERM INT
discover
boot=$(cat /proc/sys/kernel/random/boot_id)
if [ "$boot" != "$(cat "$ROOT/run/supervisor.boot-id" 2>/dev/null)" ]; then
  rm -f "$ROOT"/run/*.identity
  echo "$boot" > "$ROOT/run/supervisor.boot-id"
fi
log 'SUPERVISOR_START'
protect $$ -900
while [ ! -e "$ROOT/stop" ]; do
  protect $$ -900
  date +%s > "$ROOT/run/supervisor.heartbeat"
  free=$(available_mb)
  heat=$(temperature)
  rank=0
  while IFS= read -r pkg; do
    case "$pkg" in ''|\#*|*[!A-Za-z0-9._]*) continue;; esac
    rank=$((rank + 1))
    [ "$rank" -le "$MAX_CLONES" ] || break
    process=$(live_pid "$pkg")
    if [ -n "$process" ]; then
      stamp=$(awk '{print $22}' /proc/$process/stat 2>/dev/null)
      identity="$process.$stamp"
      previous=$(cat "$ROOT/run/$pkg.identity" 2>/dev/null)
      if [ -n "$previous" ] && [ "$previous" != "$identity" ]; then
        log "PROCESS_REPLACED $pkg old=$previous new=$identity"
        echo "$(date +%s),$pkg,$previous,$identity" >> "$ROOT/soak/replacements.csv"
      fi
      echo "$identity" > "$ROOT/run/$pkg.identity"
      if [ "$free" -ge "$((MIN_FREE_MB + 512))" ]; then
        protect "$process" "$((-100 + rank * 5))"
      else
        # Give LMK an escape under real pressure; do not make all games unkillable.
        current=$(cat /proc/$process/oom_score_adj 2>/dev/null)
        case "$current" in ''|*[!0-9-]*) ;; *) [ "$current" -lt 200 ] && echo 200 > /proc/$process/oom_score_adj;; esac
      fi
      continue
    fi
    free=$(available_mb)
    if [ "$free" -lt "$MIN_FREE_MB" ] || [ "$heat" -ge "$THERMAL_WARN_C" ]; then
      log "LAUNCH_HELD $pkg available_mb=$free temp_c=$heat"
      continue
    fi
    component=$(cmd package resolve-activity --brief -a android.intent.action.MAIN -c android.intent.category.LAUNCHER "$pkg" | tail -1)
    case "$component" in
      "$pkg"/*)
        log "LAUNCH $pkg $component"
        am start --user 0 -n "$component" >> "$ROOT/supervisor.log" 2>&1
        echo "$(date +%s),$pkg" >> "$ROOT/soak/launches.csv"
        date +%s > "$ROOT/run/supervisor.heartbeat"
        sleep "$LAUNCH_STAGGER"
        date +%s > "$ROOT/run/supervisor.heartbeat";;
      *) log "LAUNCH_FAILED $pkg no resolved activity";;
    esac
  done < "$ROOT/clones.conf"
  for process in $(pidof com.termux); do protect "$process" -900; done
  [ "$heat" -ge "$THERMAL_WARN_C" ] && log "THERMAL_BACKOFF $heat: new launches paused; hardware protections retained"
  date +%s > "$ROOT/run/supervisor.heartbeat"
  sleep "$CHECK_INTERVAL"
done
