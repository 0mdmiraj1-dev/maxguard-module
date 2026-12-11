#!/system/bin/sh
# MaxGuard late-start service.
# Phase 0: records that the module loaded. No firewall rules, no daemon.
# Runs after boot, in the background, so it can never block booting.

MODDIR=${0%/*}
DATA_DIR=/data/adb/maxguard
LOG="$DATA_DIR/logs/service.log"

mkdir -p "$DATA_DIR/logs"

# Wait for boot to finish (max 5 minutes), then log and exit.
i=0
while [ "$(getprop sys.boot_completed)" != "1" ] && [ "$i" -lt 300 ]; do
  sleep 1
  i=$((i + 1))
done

{
  echo "$(date '+%Y-%m-%d %H:%M:%S') boot_completed after ${i}s"
  "$MODDIR/bin/maxguardd" version 2>&1
} >> "$LOG"

# Keep the log small.
if [ "$(wc -l < "$LOG")" -gt 500 ]; then
  tail -n 200 "$LOG" > "$LOG.tmp" && mv "$LOG.tmp" "$LOG"
fi
