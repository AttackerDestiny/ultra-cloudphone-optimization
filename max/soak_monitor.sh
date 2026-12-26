#!/system/bin/sh
. /data/local/tmp/redfinger_max/common.sh
LOG_NAME=monitor.log
exec 9> "$ROOT/run/monitor.lock"
flock -n 9 || exit 0
echo $$ > "$ROOT/run/monitor.pid"
trap 'rm -f "$ROOT/run/monitor.pid"' EXIT
trap 'exit 0' TERM INT
boot=$(cat /proc/sys/kernel/random/boot_id)
prior=$(cat "$ROOT/soak/boot-id" 2>/dev/null)
if [ "$boot" != "$prior" ]; then
  if [ -e "$ROOT/soak/started" ]; then
    archive="$ROOT/soak/preboot-$(cat "$ROOT/soak/started")"
    mkdir -p "$archive"
    for file in samples.csv started completed one-hour-reached; do
      [ -e "$ROOT/soak/$file" ] && mv "$ROOT/soak/$file" "$archive/$file"
    done
  fi
  echo "$boot" > "$ROOT/soak/boot-id"
fi
[ -e "$ROOT/soak/started" ] || date +%s > "$ROOT/soak/started"
[ -f "$ROOT/soak/samples.csv" ] || echo 'epoch,elapsed_s,available_mb,swap_used_mb,max_temp_c,clones_alive,cpu_idle_percent,replacements,launches' > "$ROOT/soak/samples.csv"
start=$(cat "$ROOT/soak/started")
prev_total=0; prev_idle=0; tick=0
while [ ! -e "$ROOT/stop" ]; do
  now=$(date +%s)
  elapsed=$((now - start))
  set -- $(awk '/^cpu / {total=0; for(i=2;i<=9;i++)total+=$i; printf "%.0f %.0f", total,$5+$6; exit}' /proc/stat)
  total=$1; idle=$2; idle_pct=NA
  if [ "$prev_total" -gt 0 ] && [ "$total" -gt "$prev_total" ]; then idle_pct=$(((idle-prev_idle)*100/(total-prev_total))); fi
  prev_total=$total; prev_idle=$idle
  count=0
  while IFS= read -r pkg; do [ -n "$(live_pid "$pkg")" ] && count=$((count+1)); done < "$ROOT/clones.conf"
  free=$(available_mb)
  swap=$(awk '/SwapTotal/ {t=$2} /SwapFree/ {printf "%.0f",(t-$2)/1024}' /proc/meminfo)
  heat=$(temperature)
  replacements=0; launches=0
  [ -f "$ROOT/soak/replacements.csv" ] && replacements=$(wc -l < "$ROOT/soak/replacements.csv")
  [ -f "$ROOT/soak/launches.csv" ] && launches=$(wc -l < "$ROOT/soak/launches.csv")
  echo "$now,$elapsed,$free,$swap,$heat,$count,$idle_pct,$replacements,$launches" >> "$ROOT/soak/samples.csv"
  date +%s > "$ROOT/run/monitor.heartbeat"
  if [ "$tick" = 0 ]; then sh "$ROOT/measure.sh" "window-$now" >> "$ROOT/monitor.log" 2>&1; fi
  if [ "$elapsed" -ge 3600 ] && [ ! -e "$ROOT/soak/one-hour-reached" ]; then
    date +%s > "$ROOT/soak/one-hour-reached"
    log 'ONE_HOUR_REACHED: see raw samples; availability is sampled, not continuous proof'
  fi
  if [ "$elapsed" -ge "$SOAK_SECONDS" ]; then
    date +%s > "$ROOT/soak/completed"
    log '24_HOUR_MONITOR_COMPLETE; watchdog and supervisor continue'
    break
  fi
  tick=$(( (tick + 1) % 5 ))
  sleep 60
done
