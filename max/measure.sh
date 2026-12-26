#!/system/bin/sh
. /data/local/tmp/redfinger_max/common.sh
discover
tag=${1:-sample}
case "$tag" in ''|*[!A-Za-z0-9_.-]*) exit 2;; esac
dest="$ROOT/soak/$tag"
mkdir -p "$dest"
dumpsys SurfaceFlinger --list > "$dest/layers.txt"
for phase in before after; do
  awk '{print $1}' /proc/uptime > "$dest/$phase.uptime"
  while IFS= read -r pkg; do
    [ -n "$pkg" ] || continue
    layer=$(grep -F "SurfaceView - $pkg/" "$dest/layers.txt" | grep '^SurfaceView - ' | head -1)
    if [ -n "$layer" ]; then
      dumpsys SurfaceFlinger --latency "$layer" > "$dest/$pkg.$phase.latency" 2>&1
    fi
  done < "$ROOT/clones.conf"
  [ "$phase" = before ] && sleep "$FRAME_SAMPLE_SECONDS"
done
echo 'package,presentations_per_second,new_presentations,sample_seconds,status' > "$dest/frames.csv"
elapsed=$(awk 'NR==FNR {a=$1; next} {printf "%.3f",$1-a}' "$dest/before.uptime" "$dest/after.uptime")
while IFS= read -r pkg; do
  [ -n "$pkg" ] || continue
  before="$dest/$pkg.before.latency"; after="$dest/$pkg.after.latency"
  if [ ! -s "$before" ] || [ ! -s "$after" ]; then
    echo "$pkg,NA,0,$elapsed,NO_SURFACE_OR_TIMESTAMPS" >> "$dest/frames.csv"
    continue
  fi
  awk -v pkg="$pkg" -v span="$elapsed" '
    NR==FNR {if (NF==3 && $2>0 && $2<9e18 && $2>last) last=$2; next}
    NF==3 && $2>last && $2>0 && $2<9e18 {if (!seen[$2]++) count++}
    END {
      if (span<=0) print pkg ",NA,0,0,INVALID_WINDOW";
      else if (!count) print pkg ",NA,0," span ",NO_NEW_PRESENTATIONS";
      else printf "%s,%.2f,%d,%.3f,%s\n",pkg,count/span,count,span,(count>=120?"BUFFER_LIMITED_LOWER_BOUND":"COMPOSITOR_PRESENTATION_RATE");
    }' "$before" "$after" >> "$dest/frames.csv"
done < "$ROOT/clones.conf"
top -b -n 1 -m 15 > "$dest/top.txt" 2>&1
cat /proc/meminfo > "$dest/meminfo.txt"
cat /proc/pressure/cpu > "$dest/cpu-pressure.txt"
cat /proc/pressure/memory > "$dest/memory-pressure.txt"
temperature > "$dest/thermal-max-c.txt"
cat "$dest/frames.csv"
