#!/bin/bash
# Validate Settings-switch candidate payload.
set -euo pipefail
FB=/usr/local/bin/fastboot
ADB=/usr/local/bin/adb
BOOT=/mnt/c/gt5boot/boot.img
SYS=/mnt/c/gt5boot/system.apfs
PAY=/mnt/c/gt5boot/run-payload.battery.final.bin
LOG=/mnt/c/gt5boot/final-run.battery.final.log
OUT=/mnt/c/gt5boot/final-join.battery.final.log
: > "$LOG"; : > "$OUT"
say(){ echo "[$(date +%H:%M:%S)] $*" | tee -a "$LOG"; }
say "=== Settings switches validation ==="
$FB devices | tee -a "$LOG"
MODE=$($FB getvar product 2>&1 | grep -m1 '^product:' || true)
say "product=$MODE"
if echo "$MODE" | grep -q 'xnuloader'; then
  say "--- reset chain: xnuloader -> Android -> standard fastboot ---"
  $FB reboot 2>&1 | tee -a "$LOG" || true
  $ADB wait-for-device 2>&1 | tee -a "$LOG"
  sleep 5
  $ADB reboot bootloader 2>&1 | tee -a "$LOG"
  for i in $(seq 1 30); do
    MODE=$($FB getvar product 2>&1 | grep -m1 '^product:' || true)
    echo "$MODE" | grep -q 'pineapple' && break
    sleep 1
  done
  say "product after reset=$MODE"
fi
if ! echo "$MODE" | grep -q 'pineapple'; then say "ERROR: not in standard fastboot"; exit 2; fi
sha256sum "$PAY" "$SYS" | tee -a "$LOG"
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
