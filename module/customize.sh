# MaxGuard install script. Sourced by the root manager's installer.
# shellcheck shell=sh
# shellcheck disable=SC2034,SC2154

SKIPUNZIP=0
DATA_DIR=/data/adb/maxguard

ui_print "- MaxGuard $(grep_prop version "$MODPATH/module.prop")"

if [ "$ARCH" != "arm64" ]; then
  abort "! MaxGuard supports arm64 only (this device: $ARCH)"
fi

if [ "$API" -lt 30 ]; then
  abort "! MaxGuard needs Android 11 (API 30) or newer (this device: API $API)"
fi

if [ "$KSU" = "true" ]; then
  ui_print "- Root manager: KernelSU (not tested yet, Magisk is the main target)"
elif [ "$APATCH" = "true" ]; then
  ui_print "- Root manager: APatch (not tested yet, Magisk is the main target)"
else
  ui_print "- Root manager: Magisk $MAGISK_VER ($MAGISK_VER_CODE)"
fi

if [ ! -f "$MODPATH/bin/maxguardd" ]; then
  abort "! Daemon binary missing from the zip. Download the zip built by GitHub Actions."
fi

# Private data folder: root only. Kept on uninstall only if the user asks (Phase 1+).
mkdir -p "$DATA_DIR/logs"
chmod 0700 "$DATA_DIR"
chown 0:0 "$DATA_DIR"

set_perm_recursive "$MODPATH" 0 0 0755 0644
set_perm "$MODPATH/bin/maxguardd" 0 0 0755
set_perm_recursive "$MODPATH/tools" 0 0 0755 0755

ui_print "- Phase 0 build: nothing runs at boot and no firewall rules are added."
ui_print "- Open Magisk > Modules > MaxGuard > Action to run the device check."
