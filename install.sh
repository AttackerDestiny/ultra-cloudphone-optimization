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
su -c 'pm path com.termux.boot' >/dev/null 2>&1 || {
  echo 'Install Termux:Boot from https://github.com/termux/termux-boot/releases then rerun this installer.'
  exit 1
}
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
# Activate the installed Boot helper so Android can deliver its boot receiver.
su -c 'component=$(cmd package resolve-activity --brief -a android.intent.action.MAIN -c android.intent.category.LAUNCHER com.termux.boot | tail -1); case "$component" in com.termux.boot/*) am start --user 0 -n "$component" >/dev/null;; *) echo "Open Termux:Boot once to activate reboot startup." >&2; exit 1;; esac'
# Migrate only the exact older phone14 watchdog, preserving its saved originals.
su -c 'old=/data/local/tmp/phone14-optimize/extended; if [ -f "$old/watchdog.sh" ]; then touch "$old/stop"; p=$(cat "$old/pid" 2>/dev/null); case "$p" in ""|*[!0-9]*) ;; *) if tr "\000" " " < /proc/$p/cmdline 2>/dev/null | grep -Fq "$old/watchdog.sh"; then kill "$p"; fi;; esac; fi'
if su -c 'test -f /data/local/tmp/redfinger_max/start.sh'; then
  ultra-optimize stop
  su -c '/system/bin/sh /data/local/tmp/redfinger_max/start.sh start'
else
  ultra-optimize performance-on
  ultra-optimize start
fi
echo 'Installed and running automatically. Reboot hook installed through Termux:Boot.'
echo 'Allow Termux and Termux:Boot in provider background/autostart controls if required.'
echo 'No daily commands needed. To remove: press Ctrl+C for a prompt if needed, then paste the README uninstall command.'
