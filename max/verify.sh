#!/system/bin/sh
. /data/local/tmp/redfinger_max/common.sh
fail=0
check() {
  local name value expected
  name=$1; value=$2; expected=$3
  if [ "$value" = "$expected" ]; then printf 'PASS %-30s %s\n' "$name" "$value"; else printf 'FAIL %-30s actual=%s expected=%s\n' "$name" "$value" "$expected"; fail=$((fail+1)); fi
}
check SDK "$(getprop ro.build.version.sdk)" 29
check 'effective resolution' "$(wm size | tail -1 | sed 's/.*size: //')" "$TARGET_SIZE"
check 'effective density' "$(wm density | tail -1 | sed 's/.*density: //')" "$TARGET_DENSITY"
check 'physical refresh request' "$(settings get system peak_refresh_rate)" 30.0
check 'Termux standby bucket' "$(am get-standby-bucket com.termux)" 10
for op in RUN_IN_BACKGROUND RUN_ANY_IN_BACKGROUND; do
  actual=$(cmd appops get com.termux "$op" | sed -n "s/^$op: *\([a-z]*\).*/\1/p")
  check "$op" "$actual" allow
done
value=no; dumpsys deviceidle whitelist | grep -F ',com.termux,' >/dev/null && value=yes
check 'Termux whitelist' "$value" yes
value=no; dumpsys power | grep -i 'termux:service-wakelock' >/dev/null && value=yes
check 'Termux wake lock' "$value" yes
for name in watchdog supervisor monitor; do
  script=$name.sh
  [ "$name" = supervisor ] && script=farm_supervisor.sh
  [ "$name" = monitor ] && script=soak_monitor.sh
  value=no; alive_script "$ROOT/run/$name.pid" "$script" && value=yes
  check "$name running" "$value" yes
  beat=$(cat "$ROOT/run/$name.heartbeat" 2>/dev/null)
  fresh=no; now=$(date +%s)
  case "$beat" in ''|*[!0-9]*) ;; *) [ "$((now-beat))" -le 120 ] && fresh=yes;; esac
  check "$name heartbeat <=120s" "$fresh" yes
done
count=0
while IFS= read -r pkg; do
  pid=$(live_pid "$pkg")
  check "$pkg alive" "${pid:+yes}" yes
  [ -n "$pid" ] && count=$((count+1))
done < "$ROOT/clones.conf"
check 'clone count' "$count" "$MAX_CLONES"
free=$(available_mb); value=no; [ "$free" -ge "$MIN_FREE_MB" ] && value=yes
check "RAM >=${MIN_FREE_MB}MiB ($free)" "$value" yes
heat=$(temperature); value=no; [ "$heat" -lt "$THERMAL_WARN_C" ] && value=yes
check "temperature <${THERMAL_WARN_C}C ($heat)" "$value" yes
value=no; [ -f /data/data/com.termux/files/home/.termux/boot/01-redfinger-max.sh ] && value=yes
check 'Termux boot hook installed' "$value" yes
for service in statsd incidentd logcatd traced_kprobes; do
  state=$(getprop init.svc.$service)
  [ -n "$state" ] && check "$service" "$state" stopped
done
echo "INFO LMK unchanged: $(getprop sys.lmk.minfree_levels)"
echo 'INFO GPU/CPU host clocks and thermal mitigation unchanged; no host isolation proof.'
echo 'INFO gfxinfo is not native-game FPS. See soak/*/frames.csv presentation samples.'
echo "FAILURES=$fail"
[ "$fail" -eq 0 ]
