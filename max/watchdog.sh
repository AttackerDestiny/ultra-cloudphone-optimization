#!/system/bin/sh
. /data/local/tmp/redfinger_max/common.sh
LOG_NAME=watchdog.log
exec 9> "$ROOT/run/watchdog.lock"
flock -n 9 || exit 0
echo $$ > "$ROOT/run/watchdog.pid"
trap 'rm -f "$ROOT/run/watchdog.pid"' EXIT
trap 'exit 0' TERM INT
log 'WATCHDOG_START'
protect $$ -900
tick=0
while [ ! -e "$ROOT/stop" ]; do
  protect $$ -900
  now=$(date +%s)
  date +%s > "$ROOT/run/watchdog.heartbeat"
  for process in $(pidof com.termux); do protect "$process" -900; done
  if ! dumpsys power | grep -i 'termux:service-wakelock' >/dev/null; then
    am startservice --user 0 -a com.termux.service_wake_lock com.termux/com.termux.app.TermuxService >> "$ROOT/watchdog.log" 2>&1
  fi
  stale=0
  if alive_script "$ROOT/run/supervisor.pid" farm_supervisor.sh; then
    beat=$(cat "$ROOT/run/supervisor.heartbeat" 2>/dev/null)
    case "$beat" in ''|*[!0-9]*) stale=1;; *) [ "$((now - beat))" -gt 120 ] && stale=1;; esac
    if [ "$stale" = 1 ]; then
      log "SUPERVISOR_STALE pid=$p"
      kill "$p" 2>/dev/null
      for child in $(ps -A -o PID,PPID,NAME | awk -v parent="$p" '$2==parent && $3=="sleep" {print $1}'); do kill "$child" 2>/dev/null; done
    fi
  fi
  if ! alive_script "$ROOT/run/supervisor.pid" farm_supervisor.sh; then
    log 'SUPERVISOR_RESTART'
    setsid nohup sh "$ROOT/farm_supervisor.sh" >> "$ROOT/boot.log" 2>&1 </dev/null 9>&- &
  fi
  if ! alive_script "$ROOT/run/monitor.pid" soak_monitor.sh; then
    if [ ! -e "$ROOT/soak/completed" ]; then
      setsid nohup sh "$ROOT/soak_monitor.sh" >> "$ROOT/boot.log" 2>&1 </dev/null 9>&- &
    fi
  fi
  if [ "$tick" = 0 ]; then
    setsid nohup sh "$ROOT/redfinger_max.sh" --reapply >> "$ROOT/boot.log" 2>&1 </dev/null 9>&- &
  fi
  tick=$(( (tick + 1) % 20 ))
  sleep 30
done
