#!/bin/bash
set -uo pipefail
ADB=/usr/local/bin/adb
FB=/usr/local/bin/fastboot
OUT=/mnt/c/gt5boot/GT5Pro-IMG/audio-vendor/libs
mkdir -p "$OUT"
pkill -9 -x adb 2>/dev/null || true
$ADB start-server >/dev/null 2>&1 || true
if [ "$($ADB get-state 2>/dev/null | tr -d '\r\n')" = device ]; then
  echo "already Android"
else
  MODE=$(timeout 8 $FB getvar product 2>&1 | grep -m1 '^product:' || true)
  echo "fastboot product=$MODE"
  $FB reboot >/dev/null 2>&1 || true
  $ADB wait-for-device
fi
$ADB root >/dev/null 2>&1 || true
$ADB wait-for-device
echo "id=$($ADB shell id 2>/dev/null | tr -d '\r\n')"
$ADB shell 'find /vendor/lib64 /vendor/lib /system/lib64 -maxdepth 2 -type f \( -iname "*audioreach*" -o -iname "*q6apm*" -o -iname "*gpr*" -o -iname "*soundwire*" -o -iname "*wsa*" \) 2>/dev/null' | tr -d '\r' | while read -r p; do
  [ -n "$p" ] || continue
  name=$(echo "$p" | tr '/' '_')
  $ADB pull "$p" "$OUT/$name" >/dev/null 2>&1 && echo "PULLED $p -> $name"
done
ls -lh "$OUT" | head -80
