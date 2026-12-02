#!/bin/bash
set -e
ROOT=/root/gt5pro-build/refs/HackiOS-Ace5
K=$ROOT/xnu-src/xnu-8796.121.2/BUILD/obj/DEVELOPMENT_ARM64_BCM2837/mach.development.bcm2837.unstripped
cp -f "$K" "$ROOT/out/giulia-kernel/mach.ace5-battmgr"
echo "=== installed diag kernel ==="
sha256sum "$ROOT/out/giulia-kernel/mach.ace5-battmgr"
echo "=== regen payload ==="
bash /mnt/c/gt5boot/gen_payload_battmgr.sh
echo "=== adb restart + run ==="
pkill -9 -f "/usr/local/bin/adb" 2>/dev/null || true
sleep 1
/usr/local/bin/adb start-server 2>&1 | tail -1
sleep 2
bash /mnt/c/gt5boot/final_run_battmgr.sh
