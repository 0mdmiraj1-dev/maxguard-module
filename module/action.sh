#!/system/bin/sh
# Magisk Action button.
# Phase 0: runs the read-only device check.
# From Phase 1 this button also becomes the emergency off switch.

MODDIR=${0%/*}
sh "$MODDIR/tools/check-device.sh"
