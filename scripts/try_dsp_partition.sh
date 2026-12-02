#!/bin/bash
set -uo pipefail
ADB=/usr/local/bin/adb
"$ADB" start-server >/dev/null 2>&1 || true

echo "=== candidate nodes ==="
timeout 20 "$ADB" shell ls -l /dev/block/by-name/dsp_a /dev/block/by-name/dsp_b /dev/block/mapper/vendor_a /dev/block/mapper/vendor_dlkm_a 2>&1 || true

echo "=== dd dsp_a head ==="
timeout 30 "$ADB" shell 'dd if=/dev/block/by-name/dsp_a of=/data/local/tmp/dsp_head.bin bs=4096 count=1' 2>&1 || true
timeout 30 "$ADB" pull /data/local/tmp/dsp_head.bin /mnt/c/gt5boot/dsp_head.bin 2>&1 | tail -3 || true
stat -c '%n %s' /mnt/c/gt5boot/dsp_head.bin 2>/dev/null || true

echo "=== dd mapped vendor_a head ==="
timeout 30 "$ADB" shell 'dd if=/dev/block/mapper/vendor_a of=/data/local/tmp/vendor_head.bin bs=4096 count=1' 2>&1 || true
timeout 30 "$ADB" pull /data/local/tmp/vendor_head.bin /mnt/c/gt5boot/vendor_head.bin 2>&1 | tail -3 || true
stat -c '%n %s' /mnt/c/gt5boot/vendor_head.bin 2>/dev/null || true
