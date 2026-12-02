#!/bin/bash
# Final validation run for the dual-cell battery fix (new boot.img + battery payload).
set -euo pipefail
FB=/usr/local/bin/fastboot
BOOT=/mnt/c/gt5boot/boot.img
SYS=/mnt/c/gt5boot/system.apfs
PAY=/mnt/c/gt5boot/run-payload.battery.final.bin
LOG=/mnt/c/gt5boot/final-run.battery.dualcell.log
OUT=/mnt/c/gt5boot/final-join.battery.dualcell.log
: > "$LOG"; : > "$OUT"
say(){ echo "[$(date +%H:%M:%S)] $*" | tee -a "$LOG"; }
say "=== dual-cell battery final validation ==="
MODE=$($FB getvar product 2>&1 | grep -m1 '^product:' || true)
if echo "$MODE" | grep -q 'xnuloader'; then
  $FB reboot 2>&1 | tee -a "$LOG" || true
  /usr/local/bin/adb wait-for-device 2>&1 | tee -a "$LOG" || true
  sleep 5
  /usr/local/bin/adb reboot bootloader 2>&1 | tee -a "$LOG"
  for i in $(seq 1 30); do
    MODE=$($FB getvar product 2>&1 | grep -m1 '^product:' || true)
    echo "$MODE" | grep -q 'pineapple' && break
    sleep 1
  done
fi
say "product=$MODE"
echo "$MODE" | grep -q 'pineapple' || { say "ERROR: not in standard fastboot"; exit 2; }
sha256sum "$BOOT" "$PAY" | tee -a "$LOG"
$FB boot "$BOOT" 2>&1 | tee -a "$LOG"; sleep 3
$FB oem ramdisk 2>&1 | tee -a "$LOG"
$FB stage "$SYS" 2>&1 | tee -a "$LOG"
$FB stage "$PAY" 2>&1 | tee -a "$LOG"
$FB oem run 2>&1 | tee -a "$LOG"
say "--- sleep 200s ---"
sleep 200
$FB getvar result 2>&1 | tee -a "$LOG"
$FB get_staged "$OUT" 2>&1 | tee -a "$LOG"
say "FINAL LOG PATH=$OUT"
say "FINAL LOG SIZE=$(stat -c %s "$OUT" 2>/dev/null || echo 0)"
say "=== DONE ==="
