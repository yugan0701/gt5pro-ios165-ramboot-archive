#!/bin/bash
# Validation run: K90-ported eagl state-machine fixes on the delivered baseline.
set -euo pipefail
FB=/usr/local/bin/fastboot
ADB=/usr/local/bin/adb
BOOT=/mnt/c/gt5boot/boot.img.bak.identity.1796102763
SYS=/mnt/c/gt5boot/system.apfs
PAY=/mnt/c/gt5boot/run-payload.dirtyregions.bin
LOG=/mnt/c/gt5boot/final-run.display.dirtyregions.log
OUT=/mnt/c/gt5boot/final-join.display.dirtyregions.log
: > "$LOG"; : > "$OUT"
say(){ echo "[$(date +%H:%M:%S)] $*" | tee -a "$LOG"; }
say "=== fb_clear diagnostic (full panel clear before each frame, CA_DISABLE_DIRTY_REGIONS=1) ==="
say "--- starting adb server (generous timeout) ---"
timeout 25 $ADB start-server 2>&1 | tee -a "$LOG" || true
drive_to_pineapple(){
  for i in $(seq 1 150); do
    MODE=$(timeout 4 $FB getvar product 2>&1 | grep -m1 '^product:' || true)
    if echo "$MODE" | grep -q 'pineapple'; then
      say "product=$MODE (ready)"
      return 0
    fi
    A=$(timeout 15 $ADB get-state 2>/dev/null | tr -d '\r\n' || true)
    if [ "$A" = device ]; then
      say "--- adb device, rebooting to bootloader ---"
      timeout 20 $ADB reboot bootloader 2>&1 | tee -a "$LOG" || true
      sleep 6
      continue
    fi
    if echo "$MODE" | grep -q 'xnuloader'; then
      say "--- xnuloader, rebooting toward Android ---"
      timeout 8 $FB reboot 2>&1 | tee -a "$LOG" || true
      sleep 12
      continue
    fi
    say "[$i] waiting for enumeration (adb=${A:-none} fb=${MODE:-none})"
    sleep 3
  done
  return 1
}
drive_to_pineapple || { say "ERROR: cannot reach pineapple fastboot"; exit 2; }
MODE=$(timeout 5 $FB getvar product 2>&1 | grep -m1 '^product:' || true)
echo "$MODE" | grep -q 'pineapple' || { say "ERROR: not in standard fastboot ($MODE)"; exit 2; }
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
