#!/bin/bash
# Phase 1 validation: iPhone14,3 identity spoof + fb_hz=120.
# Three-state device pre-handling (Android / xnuloader / standard fastboot), all waits bounded.
set -euo pipefail
FB=/usr/local/bin/fastboot
ADB=/usr/local/bin/adb
BOOT=/mnt/c/gt5boot/boot.img
SYS=/mnt/c/gt5boot/system.apfs
PAY=/mnt/c/gt5boot/run-payload.identity.iphone143.bin
LOG=/mnt/c/gt5boot/final-run.identity.iphone143.log
OUT=/mnt/c/gt5boot/final-join.identity.iphone143.log
: > "$LOG"; : > "$OUT"
say(){ echo "[$(date +%H:%M:%S)] $*" | tee -a "$LOG"; }
say "=== Phase1 iPhone14,3 identity spoof validation (fb_hz=120) ==="
wait_android(){
  for i in $(seq 1 180); do
    S=$($ADB get-state 2>/dev/null | tr -d '\r\n' || true)
    [ "$S" = device ] && return 0
    sleep 1
  done
  return 1
}
wait_fastboot(){
  for i in $(seq 1 40); do
    M=$(timeout 3 $FB getvar product 2>&1 | grep -m1 '^product:' || true)
    echo "$M" | grep -q 'pineapple' && return 0
    sleep 1
  done
  return 1
}
if $ADB get-state 2>/dev/null | grep -q device; then
  say "--- android detected, rebooting to standard fastboot ---"
  $ADB reboot bootloader 2>&1 | tee -a "$LOG"
  wait_fastboot || { say "ERROR: no pineapple fastboot after Android reboot"; exit 2; }
else
  MODE=$(timeout 5 $FB getvar product 2>&1 | grep -m1 '^product:' || true)
  say "product=$MODE"
  if echo "$MODE" | grep -q 'xnuloader'; then
    say "--- xnuloader detected, reset chain -> Android -> standard fastboot ---"
    $FB reboot 2>&1 | tee -a "$LOG" || true
    wait_android || { say "ERROR: Android did not come up"; exit 2; }
    sleep 3
    $ADB reboot bootloader 2>&1 | tee -a "$LOG"
    wait_fastboot || { say "ERROR: no pineapple fastboot after reset"; exit 2; }
  fi
fi
MODE=$(timeout 5 $FB getvar product 2>&1 | grep -m1 '^product:' || true)
say "product=$MODE"
echo "$MODE" | grep -q 'pineapple' || { say "ERROR: not in standard fastboot"; exit 2; }
sha256sum "$BOOT" "$PAY" | tee -a "$LOG"
say "--- boot boot.img (iPhone14,3 identity) ---"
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
