#!/system/bin/sh
. /data/local/tmp/redfinger_max/common.sh
case "${1:-start}" in
  boot) [ -e "$ROOT/stop" ] && exit 0;;
  start) rm -f "$ROOT/stop";;
  *) exit 2;;
esac
if alive_script "$ROOT/run/watchdog.pid" watchdog.sh; then
  echo "Already running: $p"; exit 0
fi
# Stop only the previous optimizer; keep its originals for layered rollback.
old=/data/data/com.termux/files/home/.local/share/ultra-cloudphone-optimization/optimize.sh
if [ -f "$old" ]; then
  touch /data/local/tmp/ultra-cloudphone-optimization/stop
  oldpid=$(cat /data/local/tmp/ultra-cloudphone-optimization/pid 2>/dev/null)
  case "$oldpid" in ''|*[!0-9]*) ;;
    *) if ps -A -o PID,ARGS | awk -v pid="$oldpid" -v script="$old daemon" '$1==pid && index($0,script) {found=1} END {exit !found}'; then
      kill "$oldpid" 2>/dev/null
      for child in $(ps -A -o PID,PPID,NAME | awk -v parent="$oldpid" '$2==parent && $3=="sleep" {print $1}'); do kill "$child" 2>/dev/null; done
    fi;;
  esac
fi
sh "$ROOT/redfinger_max.sh" --reapply >> "$ROOT/boot.log" 2>&1
setsid nohup sh "$ROOT/watchdog.sh" >> "$ROOT/boot.log" 2>&1 </dev/null &
echo 'Redfinger farm watchdog started.'
