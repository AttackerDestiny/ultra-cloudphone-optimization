#!/data/data/com.termux/files/usr/bin/bash
set -euo pipefail
REPO=https://raw.githubusercontent.com/AttackerDestiny/ultra-cloudphone-optimization/main
DEST="$HOME/.local/share/ultra-cloudphone-optimization"
PREFIX=${PREFIX:-/data/data/com.termux/files/usr}
if [[ "$HOME" != /data/data/com.termux/files/home ]]; then
  echo 'Run this installer inside the standard com.termux app.'; exit 1
fi
command -v curl >/dev/null || pkg install -y curl
command -v su >/dev/null || { echo 'Root is required for continuous device-wide maintenance.'; exit 1; }
[[ "$(su -c 'id -u')" == 0 ]] || { echo 'Grant Termux root access, then retry.'; exit 1; }
mkdir -p "$DEST" "$HOME/.termux/boot" "$PREFIX/bin"
curl -fsSL "$REPO/optimize.sh" -o "$DEST/optimize.sh.new"
chmod 700 "$DEST/optimize.sh.new"
if [[ -f "$DEST/optimize.sh" ]]; then
  bash "$DEST/optimize.sh" stop
fi
mv "$DEST/optimize.sh.new" "$DEST/optimize.sh"
cat > "$PREFIX/bin/ultra-optimize" <<'LAUNCHER'
#!/data/data/com.termux/files/usr/bin/sh
exec /system/bin/sh /data/data/com.termux/files/home/.local/share/ultra-cloudphone-optimization/optimize.sh "$@"
LAUNCHER
chmod 700 "$PREFIX/bin/ultra-optimize"
cat > "$HOME/.termux/boot/00-ultra-cloudphone.sh" <<'BOOT'
#!/data/data/com.termux/files/usr/bin/sh
/data/data/com.termux/files/usr/bin/ultra-optimize boot
BOOT
chmod 700 "$HOME/.termux/boot/00-ultra-cloudphone.sh"
# Migrate only the exact older phone14 watchdog, preserving its saved originals.
su -c 'old=/data/local/tmp/phone14-optimize/extended; if [ -f "$old/watchdog.sh" ]; then touch "$old/stop"; p=$(cat "$old/pid" 2>/dev/null); case "$p" in ""|*[!0-9]*) ;; *) if tr "\000" " " < /proc/$p/cmdline 2>/dev/null | grep -Fq "$old/watchdog.sh"; then kill "$p"; fi;; esac; fi'
ultra-optimize start
echo 'Installed. Commands: ultra-optimize status | stop | start | rollback'
echo 'For reboot startup, install/open Termux:Boot once and permit background/autostart in your provider panel.'
echo 'Custom clone packages: one per line in /data/local/tmp/ultra-cloudphone-optimization/packages.conf (edit with root).'
