#!/system/bin/sh
# MaxGuard Phase 0 device check.
#
# Read-only, except for temporary iptables chains named MG_TEST that are
# never attached to any built-in chain (so no traffic is affected) and are
# deleted before the script ends.
#
# Run it from Magisk > Modules > MaxGuard > Action,
# or in Termux:  su -c sh /data/adb/modules/maxguard/tools/check-device.sh
#
# The report is also saved to /sdcard/Download/maxguard-check.txt

OUT=/sdcard/Download/maxguard-check.txt
TMP=/data/local/tmp/maxguard-check.$$
PASS=0
FAIL=0
WARN=0

if [ "$(id -u)" != "0" ]; then
  echo "Run this as root: su -c sh $0"
  exit 1
fi

: > "$TMP"

say()  { echo "$*" | tee -a "$TMP"; }
ok()   { PASS=$((PASS + 1)); say "  [OK]   $*"; }
bad()  { FAIL=$((FAIL + 1)); say "  [FAIL] $*"; }
warn() { WARN=$((WARN + 1)); say "  [WARN] $*"; }
info() { say "  [INFO] $*"; }
head_() { say ""; say "== $* =="; }

have() { command -v "$1" >/dev/null 2>&1; }

# ---------------------------------------------------------------- device
head_ "Device"
info "Model:      $(getprop ro.product.model) ($(getprop ro.product.device))"
info "Android:    $(getprop ro.build.version.release) (API $(getprop ro.build.version.sdk))"
info "Build:      $(getprop ro.build.display.id)"
info "Incremental:$(getprop ro.build.version.incremental)"
info "ABI:        $(getprop ro.product.cpu.abi)"
info "Slot:       $(getprop ro.boot.slot_suffix)"
info "Kernel:     $(uname -r)"
SELINUX=$(getenforce 2>/dev/null)
if [ "$SELINUX" = "Enforcing" ]; then ok "SELinux Enforcing"; else warn "SELinux is $SELINUX"; fi

API=$(getprop ro.build.version.sdk)
if [ "$(getprop ro.product.cpu.abi)" = "arm64-v8a" ]; then ok "arm64"; else bad "Not arm64"; fi
if [ "${API:-0}" -ge 30 ]; then ok "API $API (30+ needed)"; else bad "API $API is too old"; fi

# ---------------------------------------------------------------- root
head_ "Root"
if have magisk; then
  ok "Magisk $(magisk -v 2>/dev/null) ($(magisk -V 2>/dev/null))"
  ZYG=$(magisk --sqlite "SELECT value FROM settings WHERE key='zygisk'" 2>/dev/null | sed 's/.*value=//')
  if [ "$ZYG" = "1" ]; then ok "Zygisk enabled"; else warn "Zygisk not reported as enabled (value: ${ZYG:-none})"; fi
elif [ -d /data/adb/ksu ]; then
  warn "KernelSU detected (Magisk is the main target)"
elif [ -d /data/adb/ap ]; then
  warn "APatch detected (Magisk is the main target)"
else
  bad "No known root manager found"
fi

# ---------------------------------------------------------------- modules
head_ "Installed modules"
for d in /data/adb/modules/*/; do
  [ -d "$d" ] || continue
  m=$(basename "$d")
  state="enabled"
  [ -f "$d/disable" ] && state="disabled"
  [ -f "$d/remove" ] && state="remove-pending"
  info "$m: $state"
done
for m in reqable-magisk trustusercerts; do
  if [ -d "/data/adb/modules/$m" ] && [ ! -f "/data/adb/modules/$m/disable" ]; then
    warn "$m is enabled. Disable it before testing MaxGuard HTTPS (Phase 4)."
  fi
done
if [ -d /data/adb/modules/zygisk_lsposed ] && [ ! -f /data/adb/modules/zygisk_lsposed/disable ]; then
  ok "LSPosed module present and enabled"
else
  warn "LSPosed not found or disabled (needed in Phase 6)"
fi

# ---------------------------------------------------------------- iptables
head_ "iptables"
IPT4=$(command -v iptables)
IPT6=$(command -v ip6tables)
if [ -n "$IPT4" ]; then ok "iptables: $IPT4 ($(iptables -V 2>&1))"; else bad "iptables not found"; fi
if [ -n "$IPT6" ]; then ok "ip6tables: $IPT6 ($(ip6tables -V 2>&1))"; else bad "ip6tables not found"; fi

# try <label> <required|optional> <cmd> <table> <rule...>
# Adds one rule to the temporary MG_TEST chain of <table>, records the result.
try() {
  label=$1; level=$2; cmd=$3; table=$4; shift 4
  if "$cmd" -w 5 -t "$table" -A MG_TEST "$@" >/dev/null 2>"$TMP.err"; then
    ok "$label"
  else
    msg=$(head -n 1 "$TMP.err")
    if [ "$level" = "required" ]; then bad "$label ($msg)"; else warn "$label, optional ($msg)"; fi
  fi
}

cleanup_chains() {
  for cmd in iptables ip6tables; do
    for t in filter nat mangle; do
      "$cmd" -w 5 -t "$t" -F MG_TEST >/dev/null 2>&1
      "$cmd" -w 5 -t "$t" -X MG_TEST >/dev/null 2>&1
    done
  done
}
trap cleanup_chains EXIT INT TERM
cleanup_chains

for cmd in iptables ip6tables; do
  [ -n "$(command -v "$cmd")" ] || continue
  say ""
  say "  -- $cmd functional tests (temporary chain, not attached) --"
  for t in filter nat mangle; do
    if "$cmd" -w 5 -t "$t" -N MG_TEST >/dev/null 2>"$TMP.err"; then
      ok "$cmd table $t usable"
    else
      bad "$cmd table $t not usable ($(head -n 1 "$TMP.err"))"
    fi
  done
  try "$cmd owner match (--uid-owner)"        required "$cmd" filter -m owner --uid-owner 0 -j RETURN
  try "$cmd REJECT target"                    required "$cmd" filter -p tcp -j REJECT
  try "$cmd conntrack match"                  required "$cmd" filter -m conntrack --ctstate ESTABLISHED -j RETURN
  try "$cmd multiport match"                  optional "$cmd" filter -p tcp -m multiport --dports 80,443 -j RETURN
  try "$cmd NFLOG target"                     optional "$cmd" filter -j NFLOG --nflog-group 7
  try "$cmd nat REDIRECT tcp (proxy)"         required "$cmd" nat -p tcp -j REDIRECT --to-ports 18080
  try "$cmd nat REDIRECT udp 53 (DNS)"        required "$cmd" nat -p udp --dport 53 -j REDIRECT --to-ports 15353
  try "$cmd nat owner match"                  required "$cmd" nat -m owner --uid-owner 0 -j RETURN
  try "$cmd mangle MARK target"               optional "$cmd" mangle -j MARK --set-mark 0x4d47
  try "$cmd mangle TPROXY target"             optional "$cmd" mangle -p udp -j TPROXY --on-port 18080 --tproxy-mark 0x4d47
done
cleanup_chains

# ---------------------------------------------------------------- kernel config
head_ "Kernel config"
if [ -r /proc/config.gz ] && have zcat; then
  for opt in CONFIG_NETFILTER_XT_MATCH_OWNER CONFIG_NETFILTER_XT_TARGET_REDIRECT \
             CONFIG_NETFILTER_XT_TARGET_TPROXY CONFIG_IP6_NF_NAT CONFIG_NF_CONNTRACK \
             CONFIG_BPF_SYSCALL CONFIG_NETFILTER_XT_TARGET_NFLOG; do
    v=$(zcat /proc/config.gz | grep "^$opt=" | cut -d= -f2)
    info "$opt=${v:-not set}"
  done
else
  info "/proc/config.gz not available (the functional tests above are what count)"
fi
if [ -d /sys/fs/bpf ]; then info "BPF fs mounted, $(ls /sys/fs/bpf 2>/dev/null | wc -l) entries"; fi

# ---------------------------------------------------------------- certificates
head_ "Certificate store"
if [ -d /apex/com.android.conscrypt/cacerts ]; then
  if [ "${API:-0}" -ge 34 ]; then
    warn "Android 14+ APEX CA store in use; CA install needs the APEX method"
  else
    info "APEX cacerts folder exists, but API $API still reads /system (fine)"
  fi
fi
N=$(ls /system/etc/security/cacerts 2>/dev/null | wc -l)
if [ "$N" -gt 0 ]; then ok "/system/etc/security/cacerts has $N certificates"; else bad "/system/etc/security/cacerts missing"; fi
U=$(ls /data/misc/user/0/cacerts-added 2>/dev/null | wc -l)
info "User-added CAs: $U"

# ---------------------------------------------------------------- DNS
head_ "DNS"
PDNS=$(settings get global private_dns_mode 2>/dev/null)
PSPEC=$(settings get global private_dns_specifier 2>/dev/null)
info "Private DNS mode: ${PDNS:-unknown} ${PSPEC:+($PSPEC)}"
if [ "$PDNS" = "hostname" ]; then warn "Private DNS (DoT) is on; MaxGuard will ask to turn it off in Phase 5"; fi

# ---------------------------------------------------------------- ports and apps
head_ "Ports and apps"
for p in 18080 15353; do
  hex=$(printf '%04X' "$p")
  if grep -qi ":$hex " /proc/net/tcp /proc/net/tcp6 /proc/net/udp /proc/net/udp6 2>/dev/null; then
    warn "Port $p already in use (MaxGuard will pick another)"
  else
    ok "Port $p free"
  fi
done
if [ -d /data/data/com.termux ]; then
  info "Termux UID: $(stat -c %u /data/data/com.termux 2>/dev/null)"
else
  warn "Termux not installed (needed for the test scripts)"
fi
info "Memory: $(grep MemAvailable /proc/meminfo | tr -s ' ')"

# ---------------------------------------------------------------- daemon
head_ "MaxGuard daemon"
BIN=/data/adb/modules/maxguard/bin/maxguardd
if [ -x "$BIN" ]; then
  if out=$("$BIN" version 2>&1); then ok "$out"; else bad "daemon failed to run: $out"; fi
else
  warn "daemon binary not found at $BIN"
fi

# ---------------------------------------------------------------- summary
head_ "Summary"
say "  $PASS OK, $WARN warnings, $FAIL failures"
if [ "$FAIL" -eq 0 ]; then
  say "  Result: ready for Phase 1"
else
  say "  Result: send this report to Claude before Phase 1"
fi

if cp "$TMP" "$OUT" 2>/dev/null; then
  echo ""
  echo "Saved to $OUT"
fi
rm -f "$TMP" "$TMP.err"
