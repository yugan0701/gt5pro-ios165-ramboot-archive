#!/bin/bash
# Battmgr/ADSP recovery: bring up the audio DSP (IPCC 0x406000) and read the real
# battery SOC from the DSP's battery manager over PMIC_RTR_ADSP_APPS (1% precision, live).
# Uses full ADSP/CDSP firmware system image; cmdline adsp=1 battmgr=2 (no battery=1).
set -euo pipefail
FB=/usr/local/bin/fastboot
BOOT=/mnt/c/gt5boot/boot.img
SYS=/mnt/c/gt5boot/system.apfs.a2d        # full 48MB ADSP/CDSP firmware in /fw
PAY=/mnt/c/gt5boot/run-payload.battmgr.bin
LOG=/mnt/c/gt5boot/final-run.battmgr.log
OUT=/mnt/c/gt5boot/final-join.battmgr.log
: > "$LOG"; : > "$OUT"
say(){ echo "[$(date +%H:%M:%S)] $*" | tee -a "$LOG"; }
say "=== battmgr/ADSP recovery validation (adsp=1 battmgr=2, full firmware) ==="
ADB=/usr/local/bin/adb
wait_android(){
  for i in $(seq 1 90); do
    S=$(timeout 3 $ADB get-state 2>/dev/null | tr -d '\r\n' || true)
    [ "$S" = device ] && return 0
    sleep 1
  done
  return 1
}
wait_fastboot(){
  for i in $(seq 1 40); do
    MODE=$(timeout 3 $FB getvar product 2>&1 | grep -m1 '^product:' || true)
    echo "$MODE" | grep -q 'pineapple' && return 0
    sleep 1
  done
  return 1
}
# Case 0: device is in Android (current state) -> reboot straight to standard fastboot.
CUR=$(timeout 3 $ADB get-state 2>/dev/null | tr -d '\r\n' || true)
if [ "$CUR" = device ]; then
  # Capture Android's ground-truth SOC before leaving Android (for DXE field correlation).
  ALVL=$($ADB shell dumpsys battery 2>/dev/null | grep -m1 'level:' | awk '{print $2}' | tr -d '\r\n' || true)
  APLUG=$($ADB shell dumpsys battery 2>/dev/null | grep -m1 'powered:' | awk '{print $2}' | tr -d '\r\n' || true)
  say "--- ANDROID_GROUND_TRUTH level=${ALVL:-?} powered=${APLUG:-?} ---"
  $ADB reboot bootloader 2>&1 | tee -a "$LOG"
  wait_fastboot || { say "ERROR: no pineapple fastboot after Android reboot"; exit 2; }
# Case 1: device is in xnuloader fastboot -> reboot to Android, then back to standard fastboot.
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
# refresh MODE after any reboot chain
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
