#!/bin/bash
# P2 D320 graph probe run. Boundary: open/config/prepare/close only, NO start and NO shared memory.
# Keeps P1 SMMU takeover on. Uses D64AP/iPhone14,3 delivery boot + A9 battmgr cmdline.
set -euo pipefail
FB=/usr/local/bin/fastboot
ADB=/usr/local/bin/adb
BOOT=/mnt/c/gt5boot/boot.img
SYS=/mnt/c/gt5boot/system.apfs.a2d
PAY=/mnt/c/gt5boot/run-payload.p2graph.bin
LOG=/mnt/c/gt5boot/final-run.p2.log
OUT=/mnt/c/gt5boot/final-join.p2.log
: > "$LOG"; : > "$OUT"
say(){ echo "[$(date +%H:%M:%S)] $*" | tee -a "$LOG"; }
say "=== P2 D320 graph probe (D64AP/iPhone14,3, adsp=1 battmgr=2 smmutakeover=1 graphp2=1) ==="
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
  for i in $(seq 1 120); do
    MODE=$(timeout 3 $FB getvar product 2>&1 | grep -m1 '^product:' || true)
    echo "$MODE" | grep -q 'pineapple' && return 0
    sleep 1
  done
  return 1
}
CUR=$(timeout 3 $ADB get-state 2>/dev/null | tr -d '\r\n' || true)
if [ "$CUR" = device ]; then
  $ADB reboot bootloader 2>&1 | tee -a "$LOG"
  wait_fastboot || { say "ERROR: no pineapple fastboot after Android reboot"; exit 2; }
else
  MODE=$(timeout 5 $FB getvar product 2>&1 | grep -m1 '^product:' || true)
  say "product=$MODE"
  if echo "$MODE" | grep -q 'xnuloader'; then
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
say "--- sleep 210s ---"
sleep 210
say "=== post-run state ==="
say "ADB_STATE=$(timeout 5 $ADB get-state 2>&1 | tr -d '\r\n')"
say "FB_DEVICES=$(timeout 5 $FB devices 2>&1 | tr '\n' ';')"
$FB getvar result 2>&1 | tee -a "$LOG" || true
$FB get_staged "$OUT" 2>&1 | tee -a "$LOG" || true
say "FINAL LOG PATH=$OUT"
say "FINAL LOG SIZE=$(stat -c %s "$OUT" 2>/dev/null || echo 0)"
say "=== DONE ==="
