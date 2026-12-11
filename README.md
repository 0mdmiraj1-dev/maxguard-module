# MaxGuard

A systemless, root-level network keyword firewall for Android.

MaxGuard watches the network requests of every app on the phone. When a
keyword you choose appears anywhere in a request (URL, query parameters,
headers, cookies or body), it shows a notification:

```
[android_id] is used in https://api.example.com/v2/register
[ Block ]  [ Approve ]        Tap to show full request
```

- **Block**: puts the host on the blacklist.
- **Approve**: marks the host as trusted.

It needs root (Magisk first; KernelSU and APatch later) and does not need a VPN.

## Status

**Phase 0 (skeleton).** This build does nothing at boot and adds no
firewall rules. It installs the daemon binary and a device check.

| Phase | What it adds | State |
| --- | --- | --- |
| 0 | Repo, CI, device check | in progress |
| 1 | Module + firewall core, emergency off | planned |
| 2 | Plain HTTP proxy + keyword engine | planned |
| 3 | Manager app, notifications, Hold | planned |
| 4 | Local CA + HTTPS inspection | planned |
| 5 | DNS, QUIC, IPv6, strict mode | planned |
| 6 | LSPosed companion (pinning, pre-encryption) | planned |
| 7 | Optional VPN engine | planned |
| 8 | Hardening + performance | planned |
| 9 | Coverage tests + release | planned |

## Install (Phase 0)

1. Open the **Releases** page and download the zip from **Nightly**.
2. Magisk > Modules > Install from storage > pick the zip. Reboot.
3. Magisk > Modules > MaxGuard > **Action** runs the device check.
   The report is saved to `/sdcard/Download/maxguard-check.txt`.

## Recovery

MaxGuard never changes boot, system or vendor partitions and never runs
in `post-fs-data`, so it should not cause a bootloop. If something goes
wrong anyway, from least to most drastic:

1. Magisk > Modules > disable MaxGuard > reboot.
2. Magisk Safe Mode: hold Volume Down during the boot animation.
3. Bootloop protector module, or in recovery create an empty file
   `/data/adb/modules/maxguard/disable`.
4. Flash the stock `boot.img` for your exact firmware from recovery.

From Phase 1 the **Action** button also becomes an emergency off switch
that removes every MaxGuard firewall rule at once.

## Layout

```
module/           Magisk module files (scripts, module.prop, tools/)
daemon/           Rust daemon (maxguardd)
tools/package.sh  builds the flashable zip
.github/          CI: tests, arm64 build, zip, nightly release
```

## Build

CI builds everything on every push. To build by hand you need Rust with
the `aarch64-linux-android` target and the Android NDK; see
`.github/workflows/build.yml` for the exact steps.

## Privacy

MaxGuard keeps everything on the phone. It has no telemetry and makes no
network requests of its own.
