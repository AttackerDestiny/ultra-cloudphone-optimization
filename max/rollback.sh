#!/system/bin/sh
. /data/local/tmp/redfinger_max/common.sh
failed=0
touch "$ROOT/stop"
for name in watchdog supervisor monitor; do
  script=$name.sh
  [ "$name" = supervisor ] && script=farm_supervisor.sh
  [ "$name" = monitor ] && script=soak_monitor.sh
  if alive_script "$ROOT/run/$name.pid" "$script"; then
    kill "$p" 2>/dev/null
    for child in $(ps -A -o PID,PPID,NAME | awk -v parent="$p" '$2==parent && $3=="sleep" {print $1}'); do kill "$child" 2>/dev/null; done
    count=0
    while alive_script "$ROOT/run/$name.pid" "$script" && [ "$count" -lt 10 ]; do sleep 1; count=$((count+1)); done
    if alive_script "$ROOT/run/$name.pid" "$script"; then echo "Still stopping $name; retry."; exit 1; fi
  fi
done
for file in "$ROOT"/backup/setting.*; do
  [ -f "$file" ] || continue
  key=${file##*/setting.}; ns=${key%%.*}; key=${key#*.}; value=$(cat "$file")
  if [ "$value" = null ]; then settings delete "$ns" "$key" || failed=1; else settings put "$ns" "$key" "$value" || failed=1; fi
done
if [ -f "$ROOT/backup/disabled-by-max.txt" ]; then
  while IFS= read -r pkg; do pm enable --user 0 "$pkg" || failed=1; done < "$ROOT/backup/disabled-by-max.txt"
fi
for file in "$ROOT"/backup/service.*; do
  [ -f "$file" ] || continue
  [ "$(cat "$file")" = running ] || continue
  service=${file##*/service.}; start "$service" || failed=1
done
for group in foreground top-app; do
  [ -f "$ROOT/backup/cpuset.$group" ] && cat "$ROOT/backup/cpuset.$group" > /dev/cpuset/$group/cpuset.cpus
done
size=$(sed -n 's/Override size: //p' "$ROOT/backup/wm-size.txt")
density=$(sed -n 's/Override density: //p' "$ROOT/backup/wm-density.txt")
wm size "${size:-reset}" || failed=1
wm density "${density:-reset}" || failed=1
for saved in "$ROOT"/backup/package.*.saved; do
  [ -f "$saved" ] || continue
  pkg=${saved##*/package.}; pkg=${pkg%.saved}; file="$ROOT/backup/package.$pkg"
  [ -s "$file.white" ] || dumpsys deviceidle whitelist -"$pkg" || failed=1
  bucket=$(cat "$file.bucket")
  case "$bucket" in ''|*[!0-9]*) ;; *) am set-standby-bucket "$pkg" "$bucket" || failed=1;; esac
  for op in RUN_IN_BACKGROUND RUN_ANY_IN_BACKGROUND; do
    mode=$(sed -n "s/^$op: *\([a-z]*\).*/\1/p" "$file.$op" | head -1)
    case "$mode" in allow|ignore|deny|default|foreground) ;; *) mode=default;; esac
    cmd appops set "$pkg" "$op" "$mode" || failed=1
  done
done
for file in "$ROOT"/backup/oom.*; do
  [ -f "$file" ] || continue
  key=${file##*/oom.}; process=${key%%.*}; stamp=${key#*.}
  if [ "$(awk '{print $22}' /proc/$process/stat 2>/dev/null)" = "$stamp" ]; then cat "$file" > /proc/$process/oom_score_adj || failed=1; fi
done
case "$(cat "$ROOT/backup/deviceidle-status" 2>/dev/null)" in 1) dumpsys deviceidle enable || failed=1;; esac
rm -f /data/data/com.termux/files/home/.termux/boot/01-redfinger-max.sh
echo "MAX_ROLLBACK failures=$failed (earlier optimizer remains stopped)"
[ "$failed" = 0 ]
