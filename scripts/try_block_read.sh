#!/bin/bash
# Check whether adb shell can read vendor block device directly.
set -uo pipefail
FB=/usr/local/bin/fastboot
ADB=/usr/local/bin/adb

"$ADB" start-server >/dev/null 2>&1 || true
timeout 10 "$FB" reboot 2>&1 || true
for i in $(seq 1 60); do
  A=$(timeout 15 "$ADB" get-state 2>/dev/null | tr -d '\r\n' || true)
  if [ "$A" = device ]; then
    echo "ADB_READY after $i"
    break
  fi
  sleep 3
done

echo "=== block nodes ==="
timeout 20 "$ADB" shell ls -l /dev/block/by-name/vendor_a /dev/block/by-name/vendor_b 2>&1 || true
echo "=== dd 4K test ==="
timeout 30 "$ADB" shell 'dd if=/dev/block/by-name/vendor_a of=/data/local/tmp/vendor_head.bin bs=4096 count=1' 2>&1 || true
echo "=== pull test ==="
timeout 30 "$ADB" pull /data/local/tmp/vendor_head.bin /mnt/c/gt5boot/vendor_head.bin 2>&1 | tail -3 || true
stat -c '%n %s' /mnt/c/gt5boot/vendor_head.bin 2>/dev/null || true
