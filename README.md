# Kindle Cyberdeck — experimental PW4 Alpine desktop

A lightweight ARMv7 Alpine Linux chroot for a jailbroken Kindle Paperwhite 4. No firmware flashing or repartitioning. This is an experimental adaptation of [adiglase/alpine-kindle](https://github.com/adiglase/alpine-kindle), not a replacement kernel or a verified production release.

## Features

- Alpine 3.25 ARMv7, JWM desktop and Xephyr nested inside KindleOS X11 (1072 × 1448).
- Firefox ESR, uBlock Origin package, Lynx, LearningRust and Instagram DM shortcuts. Firefox defaults to private browsing, reduced motion, no smooth scrolling or autoplay, and limited cache. Enable uBlock in private windows if needed.
- Rust, Cargo, GCC, make, Nano, terminal and offline Rust exercises (`study`, `tryrs`). Cargo uses one build job and disables incremental compilation to reduce resource use.
- Offline chess: XBoard and GNU Chess, with animations and pondering disabled.
- Bluetooth menu: status, reconnect keyboard, reconnect mouse, start HID. Requires the existing Kindle HID Passthrough control service on localhost:8321; device names must uniquely match keyboard or mouse. Pair new devices in KindleOS. This is not a standalone BlueZ stack.
- Activity-based sleep timer resets every 20 seconds while powerd reports active; no global sleep lock. Manual sleep is intended to remain functional.
- Safe mode leaves Kindle UI running; experimental focus mode stops lab126_gui, preserves native X/awesome, restores pillow refresh service, checks existing SSH listeners and Bluetooth inputs at startup, and attempts to restore the UI on exit.
- 3529 MiB ext3 rootfs (3.70 decimal GB), 256 MiB disk swap image, existing host zram left alone (128 MiB on the development device).
- Detached four-connection downloader with 16 MiB chunks, progress viewer, retries, completed-part reuse and SHA-256 verification. Single-connection fallback if ranges are unavailable.
- Optional manual Upstart job, not installed automatically.

## Compatibility and safety

Target: jailbroken PW4, firmware 5.18.1.1.1, ARMv7l, Linux 4.1.15-lab126, about 490 MiB RAM. Other devices/firmware are unverified. Requires root shell (e.g. KTerm or Dropbear SSH), curl, BusyBox unzip, sha256sum, loop/ext3 and chroot support. Bluetooth keyboard/mouse recommended; upstream Onboard touchscreen keyboard was removed. Keep a recovery SSH connection and backups. Leave KindleOS rootfs read-only. Do not attach USB mass storage while mounted. Chroot is not a security sandbox; avoid untrusted programs. Disk swap may retain sensitive data on flash.

Check before installing:

```sh
uname -a
df -k /mnt/us
free -m
cat /proc/swaps
```

Allow roughly 4.4 GB for the archive plus extraction, with extra headroom. Installer requires 4,140,000 free KiB AFTER the ZIP is downloaded. Rootfs and swap occupy roughly 3.97 decimal GB installed. FAT32 has a per-file limit below 4 GiB.

## Download and install

The following downloader is pinned to build [51601174970](https://github.com/yethinnanchu/kindle-cyberdeck/actions/runs/51601174970), artifact 17773973372 (430,343,968 bytes). It expires December 27, 2026, 14:09 UTC. It does not automatically discover new builds. Run on KindleOS, not inside Alpine:

```sh
curl -fsSL https://raw.githubusercontent.com/yethinnanchu/kindle-cyberdeck/994d9f452266a8d3f2e650abec7366f242078fbe/pw4.sh -o /tmp/pw4.sh &&
sh /tmp/pw4.sh
```

Review [the script](pw4.sh) before executing it as root. It uses a third-party public artifact mirror and verifies the pinned SHA-256. Ctrl+C closes the viewer only. Reopen with `sh /tmp/pw4.sh watch`, check with `sh /tmp/pw4.sh status`, retry with `sh /tmp/pw4.sh`. SSH disconnects should not stop the worker; device sleep/reboot can interrupt it. /tmp is volatile; completed chunks live on userstore. Keep Kindle awake during transfer and restore normal sleep afterward.

When it reports VERIFIED:

```sh
sh /tmp/pw4.sh install
```

Inside Alpine run `passwd alpine`, choose a password, then `exit`. After successful setup the downloader removes the ZIP and one-time installer, not your books or rootfs.

### Alternative: any newer Actions build

Open [Actions](https://github.com/yethinnanchu/kindle-cyberdeck/actions), select a successful run and download its alpine.zip artifact. Transfer the ZIP to /mnt/us using SFTP if needed. Compare its SHA-256 to the same run's build summary before extraction. Do not use the old pinned downloader for a new artifact.

```sh
cd /mnt/us
sha256sum alpine.zip
df -k /mnt/us
```

Only after verifying the checksum and sufficient free space:

```sh
mkdir pwweb && cd pwweb &&
unzip ../alpine.zip &&
sh install.sh &&
sh deck shell
```

Run `passwd alpine` and `exit`. After successful unmount, optionally remove /mnt/us/alpine.zip and /mnt/us/pwweb/install.sh. Never overwrite an existing pwweb directory.

## Daily use

From KTerm:

```sh
sh /mnt/us/pwweb/deck safe
```

Test safe mode first. Close apps before exiting through JWM. Once safe mode works, try `sh /mnt/us/pwweb/deck focus`. For terminal only use `sh /mnt/us/pwweb/deck shell`, then `su - alpine` for ordinary work. Exit each shell normally.

To opt out of disk swap before launching: `touch /mnt/us/pwweb/no-swap`. To disable activity-based sleep resets: `touch /mnt/us/pwweb/no-idle-reset`. Remove the corresponding marker to re-enable. The global preventScreenSaver property should remain 0; it can block manual sleep.

If the Kindle UI fails to return, try `sh /mnt/us/pwweb/deck restore` over SSH. Inspect focus.log and alpine-run.log in pwweb. Do not force unmount or delete a mounted image. The optional pwweb.conf is for advanced manual Upstart use only.

Use one browser tab at a time; close Firefox before compiling. Do not disable browser sandbox protections to make it launch. Instagram, LearningRust's interactive editor, audio and hardware Bluetooth/sleep behavior are not verified. Chromium 92, current Chromium, Helium, Ladybird and a native audio bridge are not included.

## How the cloud workflow works

[Workflow source](.github/workflows/pw4-web.yml). Run Actions → PW4 Firefox desktop → Run workflow, or commit changes to the workflow on main. README edits do not trigger it.

1. Ubuntu 24.04 runner installs QEMU ARM emulation and filesystem tools.
2. Downloads upstream adiglase/alpine-kindle at pinned commit 88791f49cba1eb66628e016666a9b9847857baa8.
3. Applies the modifications defined in the workflow to upstream scripts and desktop files.
4. Calls upstream build-image.sh with ALPINE_BRANCH=v3.25, ARCH=armv7, IMAGESIZE_MB=3529, SWAP_MB=256, WITH_CHROMIUM=no. It uses the normal Alpine minirootfs/package ecosystem for that branch, not a custom distribution or a newly compiled kernel. Package versions may change on rebuild; this is not a fully reproducible pinned package snapshot.
5. Verifies Rust execution under emulation, package presence, archive integrity, BusyBox extraction, ext3 and swap formatting, nested desktop startup, X idle query, chess window and desktop exit. Firefox version is checked, not live web rendering.
6. Uploads alpine.zip for three days and writes checksum/build information to the run summary.

The workflow stays on Alpine 3.25; it does not automatically follow a newer stable branch or Alpine edge. Updating the branch requires compatibility testing. The Kindle uses its original kernel, drivers and display stack.

## Status and known limitations

Cloud build succeeded for the referenced artifact. Physical PW4 deployment remains unverified. The upstream desktop was tested on PW5, not this device. The custom launch, Bluetooth, sleep and recovery logic is experimental. SSH/Bluetooth startup checks are not a guarantee against later failures. No claim of full hardware support or browser performance is made. Report firmware, kernel, logs and reproduction steps in issues; remove private information before posting.

## Credits and licensing

Based on [adiglase/alpine-kindle](https://github.com/adiglase/alpine-kindle), itself derived from [schuhumi/alpine_kindle](https://github.com/schuhumi/alpine_kindle). Both upstream lineage and GPL-3.0 obligations must be respected. Thanks to KindleModding, KTerm, Kindle HID Passthrough, KOReader, Alpine Linux and the included software projects. Individual packages retain their own licenses.

Public source visibility alone does not establish redistribution compliance. Before distributing binaries broadly, ensure the GPL license text, copyright notices and corresponding source for modified GPL components are provided, and satisfy included packages' license requirements. This README does not certify that this repository or its artifacts already satisfy all those requirements.
