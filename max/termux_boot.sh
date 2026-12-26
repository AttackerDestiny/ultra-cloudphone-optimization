#!/data/data/com.termux/files/usr/bin/sh
# Root is already authorized on the target. No external-apps permission needed.
exec su -c '/system/bin/sh /data/local/tmp/redfinger_max/start.sh boot'
