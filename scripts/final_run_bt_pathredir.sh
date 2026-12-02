#!/bin/bash
# Bluetooth BlueTool path-redirect trial (D265).
# Device may be in xnuloader fastboot; reset to standard fastboot first.
set -euo pipefail
FB=/usr/local/bin/fastboot
ADB=/usr/local/bin/adb
BOOT=/mnt/c/gt5boot/boot.img
SYS=/mnt/c/gt5boot/system.apfs
PAY=/mnt/c/gt5boot/run-payload.bin
LOG=/mnt/c/gt5boot/final-run-bt.pathredir.log
OUT=/mnt/c/gt5boot/final-join.bt.pathredir.log
: > "$LOG"
: > "$OUT"
say(){ echo "[$(date +%H:%M:%S)] $*" | tee -a "$LOG"; }

say "=== Bluetooth BlueTool path-redirect trial ==="
say "--- preflight ---"
$FB devices | tee -a "$LOG"
MODE=$($FB getvar product 2>&1 | grep -m1 '^product:' || true)
say "product=$MODE"

if echo "$MODE" | grep -q 'xnuloader'; then
  say "--- reset chain: xnuloader -> Android -> standard fastboot ---"
  $FB reboot 2>&1 | tee -a "$LOG" || true
  say "waiting for Android..."
  $ADB wait-for-device 2>&1 | tee -a "$LOG"
  sleep 5
  $ADB reboot bootloader 2>&1 | tee -a "$LOG"
  say "waiting for standard fastboot..."
  for i in $(seq 1 30); do
    MODE=$($FB getvar product 2>&1 | grep -m1 '^product:' || true)
    echo "$MODE" | grep -q 'pineapple' && break
    sleep 1
  done
  say "product after reset=$MODE"
fi

if ! echo "$MODE" | grep -q 'pineapple'; then
  say "ERROR: not in standard fastboot (expected pineapple)"; exit 2
fi

sha256sum "$PAY" "$SYS" | tee -a "$LOG"

say "--- step 0: boot loader (xnuloader) ---"
$FB boot "$BOOT" 2>&1 | tee -a "$LOG"
sleep 3

say "--- step 1: oem ramdisk + stage resident system ---"
$FB oem ramdisk 2>&1 | tee -a "$LOG"
$FB stage "$SYS" 2>&1 | tee -a "$LOG"

say "--- step 2: stage payload ---"
$FB stage "$PAY" 2>&1 | tee -a "$LOG"

say "--- step 3: oem run ---"
$FB oem run 2>&1 | tee -a "$LOG"

say "--- step 4: sleep 200s for kernel return ---"
sleep 200

say "--- step 5: getvar result ---"
$FB getvar result 2>&1 | tee -a "$LOG"

say "--- step 6: get_staged final log ---"
$FB get_staged "$OUT" 2>&1 | tee -a "$LOG"
SZ=$(stat -c %s "$OUT" 2>/dev/null || echo 0)
say "FINAL LOG PATH=$OUT"
say "FINAL LOG SIZE=$SZ"
say "=== DONE ==="
