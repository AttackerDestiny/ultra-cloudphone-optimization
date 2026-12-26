#!/data/data/com.termux/files/usr/bin/bash
set -euo pipefail
[[ "$HOME" == /data/data/com.termux/files/home ]] || {
  echo 'Run this uninstaller inside the standard com.termux app.'; exit 1
}
command -v su >/dev/null || { echo 'Root is required to restore settings.'; exit 1; }
[[ "$(su -c 'id -u')" == 0 ]] || { echo 'Grant Termux root access, then retry.'; exit 1; }
DEST="$HOME/.local/share/ultra-cloudphone-optimization"
# Restore the separate device-specific profile first, if deployed.
if su -c 'test -f /data/local/tmp/redfinger_max/rollback.sh'; then
  su -c '/system/bin/sh /data/local/tmp/redfinger_max/rollback.sh'
  su -c 'rm -rf /data/local/tmp/redfinger_max'
fi
# Preserve code and snapshots if stopping/restoration fails.
if [[ -f "$DEST/optimize.sh" ]]; then
  /system/bin/sh "$DEST/optimize.sh" rollback
else
  su -c 'test ! -d /data/local/tmp/ultra-cloudphone-optimization' || {
    echo 'Optimizer script missing but saved state remains. Reinstall, then uninstall.'; exit 1
  }
fi
# Exact installation paths only; no game or unrelated Termux data is removed.
su -c 'rm -f /data/data/com.termux/files/home/.termux/boot/00-ultra-cloudphone.sh /data/data/com.termux/files/usr/bin/ultra-optimize; rm -rf /data/data/com.termux/files/home/.local/share/ultra-cloudphone-optimization /data/local/tmp/ultra-cloudphone-optimization'
echo 'Uninstalled: daemon stopped, saved settings restored, optimizer and boot hook removed.'
echo 'Termux, Termux:Boot, game apps, accounts, and existing farm automation were kept.'
