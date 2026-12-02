#!/bin/bash
# Controlled iOS vs Android battery comparison using the current final battery candidate.
set -euo pipefail
ADB=/usr/local/bin/adb
FB=/usr/local/bin/fastboot
BOOT=/mnt/c/gt5boot/boot.img
SYS=/mnt/c/gt5boot/system.apfs
PAY=/mnt/c/gt5boot/run-payload.battery.final.bin
LOG=/mnt/c/gt5boot/compare-battery.current.log
OUT=/mnt/c/gt5boot/final-join.battery.compare.log
: > "$LOG"
: > "$OUT"
say(){ echo "[$(date +%H:%M:%S)] $*" | tee -a "$LOG"; }
say "=== Android before iOS boot ==="
$ADB shell dumpsys battery | tee -a "$LOG"
say "--- rebooting to fastboot ---"
$ADB reboot bootloader
for i in $(seq 1 30); do
  MODE=$($FB getvar product 2>&1 | grep -m1 '^product:' || true)
  echo "$MODE" | grep -q 'pineapple' && break
  sleep 1
done
say "product=$MODE"
echo "$MODE" | grep -q 'pineapple' || { say "ERROR: not in standard fastboot"; exit 2; }
say "--- booting current iOS battery candidate ---"
$FB boot "$BOOT" 2>&1 | tee -a "$LOG"
sleep 3
$FB oem ramdisk 2>&1 | tee -a "$LOG"
$FB stage "$SYS" 2>&1 | tee -a "$LOG"
$FB stage "$PAY" 2>&1 | tee -a "$LOG"
$FB oem run 2>&1 | tee -a "$LOG"
say "--- wait 200s ---"
sleep 200
$FB getvar result 2>&1 | tee -a "$LOG"
$FB get_staged "$OUT" 2>&1 | tee -a "$LOG"
say "--- battery lines from iOS log ---"
grep -n -E 'battery: (flags|SOC)|battery: SOC=.*battery=' "$OUT" | tee -a "$LOG" || true
say "--- reset to Android ---"
$FB reboot 2>&1 | tee -a "$LOG" || true
$ADB wait-for-device 2>&1 | tee -a "$LOG" || true
sleep 5
say "=== Android after iOS run ==="
$ADB shell dumpsys battery | tee -a "$LOG"
say "=== DONE ==="
