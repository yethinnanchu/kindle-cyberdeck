#!/bin/sh
# Read-only PW4 HID/X11 check. Run in KindleOS with: sh input-check.sh
# No remounts, device grabs, Bluetooth changes, or display changes.
set -u
echo '=== Kindle ==='
uname -a
echo '=== Storage and swap ==='
df -h /mnt/us
cat /proc/swaps
echo '=== Input nodes (names and event handlers only) ==='
awk '
  /^N: Name=/ { name=$0; sub(/^N: Name=/,"",name) }
  /^H: Handlers=/ {
    handlers=$0; sub(/^H: Handlers=/,"",handlers)
    if (handlers ~ /event[0-9]+/) print name " | " handlers
  }
' /proc/bus/input/devices
echo '=== Relevant processes ==='
ps | grep -E '[k]indle-hid-passthrough|[b]utton-mapper|[X]ephyr|[X]org|[a]wesome|[k]term' || :
echo '=== X11 devices on host display ==='
if command -v xinput >/dev/null 2>&1; then
  DISPLAY=:0 xinput list --short 2>&1 || :
else
  echo 'xinput unavailable in KindleOS; no display settings changed.'
fi
echo '=== Complete ==='
echo 'Send the output, and separately say whether keys type in Kindle search.'
echo 'Do not post serial numbers, Wi-Fi credentials, or pairing keys.'
