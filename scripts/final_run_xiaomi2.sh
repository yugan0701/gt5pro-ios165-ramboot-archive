#!/bin/bash
# 第七轮：snapshot BSS dump 诊断（确认 5785 beacon 是否进 BSS 表）
set -uo pipefail
FB=/usr/local/bin/fastboot
BOOT=/mnt/c/gt5boot/boot.img
SYS=/mnt/c/gt5boot/system.apfs
PAY=/mnt/c/gt5boot/run-payload.bin
LOG=/mnt/c/gt5boot/final-run-xiaomi2.log
OUT=/mnt/c/gt5boot/final-join.xiaomi2.log
: > "$LOG"
: > "$OUT"
say(){ echo "[$(date +%H:%M:%S)] $*" | tee -a "$LOG"; }

say "=== XIAOMI PSK diag run: WPA2-PSK 4-way ==="
say "--- sha ---"
sha256sum "$PAY" "$SYS" 2>&1 | tee -a "$LOG"

say "--- step 0: boot loader ---"
$FB boot "$BOOT" 2>&1 | tee -a "$LOG"
sleep 2

say "--- step 1: oem ramdisk + stage resident system (76s) ---"
$FB oem ramdisk 2>&1 | tee -a "$LOG"
$FB stage "$SYS" 2>&1 | tee -a "$LOG"

say "--- step 2: stage payload ---"
$FB stage "$PAY" 2>&1 | tee -a "$LOG"

say "--- step 3: oem run ---"
$FB oem run 2>&1 | tee -a "$LOG"

say "--- step 4: sleep 125s for kernel return ---"
sleep 125

say "--- step 5: getvar result ---"
$FB getvar result 2>&1 | tee -a "$LOG"

say "--- step 6: get_staged final log ---"
$FB get_staged "$OUT" 2>&1 | tee -a "$LOG"
SZ=$(stat -c %s "$OUT" 2>/dev/null || echo 0)
say "FINAL LOG PATH=$OUT"
say "FINAL LOG SIZE=$SZ"
say "=== DONE ==="
