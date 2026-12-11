#!/system/bin/sh
# Runs when the module is removed in the root manager.
# Phase 0 adds no firewall rules, so only the data folder is cleaned up.
# From Phase 1 this also flushes every MaxGuard iptables/ip6tables chain.

rm -rf /data/adb/maxguard
