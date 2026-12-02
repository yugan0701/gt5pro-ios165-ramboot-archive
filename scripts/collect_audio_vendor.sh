#!/bin/bash
# Reboot xnuloader -> Android and inventory vendor audio calibration/firmware.
set -euo pipefail
FB=/usr/local/bin/fastboot
ADB=/usr/local/bin/adb
OUT=/mnt/c/gt5boot/GT5Pro-IMG/audio-vendor
mkdir -p "$OUT"
pkill -9 -x adb 2>/dev/null || true
$ADB start-server >/dev/null 2>&1 || true
MODE=$(timeout 5 $FB getvar product 2>&1 | grep -m1 '^product:' || true)
if echo "$MODE" | grep -q xnuloader; then
  $FB reboot
fi
for i in $(seq 1 120); do
  S=$(timeout 3 $ADB get-state 2>/dev/null | tr -d '\r\n' || true)
  [ "$S" = device ] && break
  sleep 1
done
S=$(timeout 3 $ADB get-state 2>/dev/null | tr -d '\r\n' || true)
[ "$S" = device ] || { echo 'ERROR: Android did not come up'; exit 2; }
echo '=== acdbdata ==='
$ADB shell 'ls -l /vendor/etc/acdbdata 2>/dev/null' | head -80
echo '=== firmware image audio-ish ==='
$ADB shell 'ls -l /vendor/firmware_mnt/image 2>/dev/null | grep -iE "wsa|wcd|acdb|audio|cirrus|cs35"' | head -80
echo '=== vendor lib audio-ish ==='
$ADB shell 'ls -l /vendor/lib64 2>/dev/null | grep -iE "cirrus|wsa|acdb|audioreach|agm"' | head -80
echo '=== etc audio-ish ==='
$ADB shell 'find /vendor/etc -maxdepth 3 -type f 2>/dev/null | grep -iE "acdb|audio|wsa|cal" | head -120'
echo DONE
