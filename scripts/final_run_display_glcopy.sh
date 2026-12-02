#!/bin/bash
# Validation run: glcopy=1 diagnostic on delivered boot/kernel/root.
set -euo pipefail
FB=/usr/local/bin/fastboot
BOOT=/mnt/c/gt5boot/boot.img.bak.identity.1796102763
SYS=/mnt/c/gt5boot/system.apfs
PAY=/mnt/c/gt5boot/run-payload.display.glcopy.bin
LOG=/mnt/c/gt5boot/final-run.display.glcopy.log
OUT=/mnt/c/gt5boot/final-join.display.glcopy.log
: > "$LOG"; : > "$OUT"
say(){ echo "[$(date +%H:%M:%S)] $*" | tee -a "$LOG"; }
say "=== glcopy diagnostic (delivery + glcopy=1) ==="
ADB=/usr/local/bin/adb
wait_android(){
  # A raw `adb get-state` blocks forever when the device is offline; cap every probe.
  for i in $(seq 1 90); do
    S=$(timeout 3 $ADB get-state 2>/dev/null | tr -d '\r\n' || true)
    [ "$S" = device ] && return 0
    sleep 1
  done
  return 1
}
wait_fastboot(){
  for i in $(seq 1 120); do
    MODE=$(timeout 4 $FB getvar product 2>&1 | grep -m1 '^product:' || true)
    echo "$MODE" | grep -q 'pineapple' && return 0
    sleep 1
  done
  return 1
}
if timeout 3 $ADB get-state 2>/dev/null | grep -q device; then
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
