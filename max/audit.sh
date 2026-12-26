#!/system/bin/sh
ROOT=/data/local/tmp/redfinger_max
umask 077
mkdir -p "$ROOT/audit" "$ROOT/backup"
capture() { name=$1; shift; "$@" > "$ROOT/audit/$name.txt" 2>&1; }
capture props getprop
capture settings-global settings list global
capture settings-system settings list system
capture settings-secure settings list secure
capture packages pm list packages -f -U
capture disabled pm list packages -d
capture processes ps -A -o PID,PPID,USER,RSS,NAME,ARGS
capture memory dumpsys meminfo
capture deviceidle dumpsys deviceidle
capture activity-settings dumpsys activity settings
capture power dumpsys power
capture display dumpsys display
capture network ip addr
capture mounts cat /proc/mounts
capture cpu cat /proc/cpuinfo
capture thermal dumpsys thermalservice
capture surfaces dumpsys SurfaceFlinger --list
{
  id; date; uptime
  echo SDK=$(getprop ro.build.version.sdk) RELEASE=$(getprop ro.build.version.release) MODEL=$(getprop ro.product.model) ABI=$(getprop ro.product.cpu.abi)
  for tool in su magisk magiskpolicy resetprop busybox flock; do command -v "$tool"; done
  ls -ld /data/adb /sbin/.magisk 2>/dev/null
  grep -E 'MemTotal|MemAvailable|SwapTotal|SwapFree' /proc/meminfo
  cat /proc/swaps /proc/pressure/cpu /proc/pressure/memory
  for policy in /sys/devices/system/cpu/cpufreq/policy*; do
    echo "$policy"; cat "$policy"/scaling_{governor,available_governors,min_freq,max_freq,cur_freq} 2>/dev/null
  done
  for node in /sys/class/devfreq/* /sys/class/kgsl/kgsl-3d0 /sys/block/zram*; do [ -e "$node" ] && ls -l "$node"; done
  for zone in /sys/class/thermal/thermal_zone*; do echo "$zone"; cat "$zone/type" "$zone/temp" "$zone/policy" 2>/dev/null; done
  for file in /proc/sys/vm/swappiness /proc/sys/vm/vfs_cache_pressure /proc/sys/vm/min_free_kbytes /proc/sys/vm/dirty_ratio /proc/sys/vm/dirty_background_ratio; do echo "$file:$(cat "$file" 2>/dev/null)"; done
  for group in foreground top-app background; do echo "cpuset $group:$(cat /dev/cpuset/$group/cpuset.cpus)"; done
  df -h /data /system /vendor
  wm size; wm density
  pm list packages -3
  cmd appops get com.termux
  am get-standby-bucket com.termux
  top -b -n 1 -m 15
} > "$ROOT/audit/summary.txt" 2>&1
if [ ! -e "$ROOT/backup/initial.saved" ]; then
  cp "$ROOT/audit/props.txt" "$ROOT/backup/props.txt"
  cp "$ROOT/audit/settings-global.txt" "$ROOT/backup/settings-global.txt"
  cp "$ROOT/audit/settings-system.txt" "$ROOT/backup/settings-system.txt"
  cp "$ROOT/audit/settings-secure.txt" "$ROOT/backup/settings-secure.txt"
  cp "$ROOT/audit/packages.txt" "$ROOT/backup/packages.txt"
  cp "$ROOT/audit/disabled.txt" "$ROOT/backup/disabled.txt"
  cp "$ROOT/audit/deviceidle.txt" "$ROOT/backup/deviceidle.txt"
  wm size > "$ROOT/backup/wm-size.txt"
  wm density > "$ROOT/backup/wm-density.txt"
  touch "$ROOT/backup/initial.saved"
fi
echo probe > "$ROOT/audit/write-probe.txt"
setprop debug.redfinger.probe 1 2> "$ROOT/audit/prop-probe-error.txt"
echo "probe=$(getprop debug.redfinger.probe)"
cat "$ROOT/audit/summary.txt"
