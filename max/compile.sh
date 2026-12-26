#!/system/bin/sh
. /data/local/tmp/redfinger_max/common.sh
LOG_NAME=compile.log
exec 9> "$ROOT/run/compile.lock"
flock -n 9 || exit 0
discover
while IFS= read -r pkg; do
  [ -n "$pkg" ] || continue
  [ -e "$ROOT/run/verified.$pkg" ] && continue
  log "DEXOPT_VERIFY_START $pkg"
  # These packed clone APKs crashed after the speed-filter experiment. Restore
  # verification-only execution rather than retaining incompatible AOT code.
  timeout 120 cmd package compile -m verify -f "$pkg" > "$ROOT/audit/dexopt-verify.$pkg.txt" 2>&1
  code=$?
  if [ "$code" = 0 ] && grep -q Success "$ROOT/audit/dexopt-verify.$pkg.txt"; then
    touch "$ROOT/run/verified.$pkg"
    log "DEXOPT_VERIFY_PASS $pkg"
  else
    log "DEXOPT_VERIFY_FAIL $pkg exit=$code $(cat "$ROOT/audit/dexopt-verify.$pkg.txt")"
  fi
  sleep 2
done < "$ROOT/clones.conf"
log 'DEXOPT_COMPLETE'
