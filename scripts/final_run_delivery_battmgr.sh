#!/bin/bash
# [SUPERSEDED 2026-12-03] Use final_run_delivery_nospoof.sh instead. This is the
# historical D64AP/iPhone14,3 validation log only; the identity spoof was later
# proven irrelevant to framerate and removed from the delivered boot.
# Final delivery validation: D64AP/iPhone14,3 delivered boot (kept because the
# identity change is part of the 120fps fix) + A9 battmgr payload
# (adsp=1 battmgr=2, real 1% SOC) + full-ADSP-firmware system image.
# Confirms the retained iPhone14,3 identity has no battery/regression side effects.
set -euo pipefail
FB=/usr/local/bin/fastboot
ADB=/usr/local/bin/adb
BOOT=/mnt/c/gt5boot/boot.img                            # delivered D64AP/iPhone14,3 boot (120fps fix)
SYS=/mnt/c/gt5boot/system.apfs.a2d
PAY=/mnt/c/gt5boot/run-payload.battmgr.a9.bin
LOG=/mnt/c/gt5boot/final-run.delivery.iphone143.log
OUT=/mnt/c/gt5boot/final-join.delivery.iphone143.log
: > "$LOG"; : > "$OUT"
say(){ echo "[$(date +%H:%M:%S)] $*" | tee -a "$LOG"; }
say "=== FINAL DELIVERY battmgr validation (D64AP/iPhone14,3 boot, adsp=1 battmgr=2) ==="
# A clean adb daemon matters: each new WSL shell can start with a dead daemon,
# which makes the initial get-state time out and misroute the reset chain.
pkill -9 -x adb 2>/dev/null || true
$ADB start-server >/dev/null 2>&1 || true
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
CUR=$(timeout 3 $ADB get-state 2>/dev/null | tr -d '\r\n' || true)
if [ "$CUR" = device ]; then
  ALVL=$($ADB shell dumpsys battery 2>/dev/null | grep -m1 'level:' | awk '{print $2}' | tr -d '\r\n' || true)
  say "--- ANDROID_GROUND_TRUTH level=${ALVL:-?} ---"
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
    ALVL=$($ADB shell dumpsys battery 2>/dev/null | grep -m1 'level:' | awk '{print $2}' | tr -d '\r\n' || true)
    say "--- ANDROID_GROUND_TRUTH level=${ALVL:-?} ---"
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
