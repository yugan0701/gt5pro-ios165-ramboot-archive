#!/bin/bash
# Standalone staged-log retrieval for A2m-diag.
# The original final_run script was cancelled during get_staged, so only this
# final step is retried here. No re-flash, no payload regeneration.
set -uo pipefail
FB=/usr/local/bin/fastboot
ADB=/usr/local/bin/adb
OUT=/mnt/c/gt5boot/final-join.audio.a2m-diag.log
LOG=/mnt/c/gt5boot/get-staged-a2m.log
: > "$LOG"
say(){ echo "[$(date +%H:%M:%S)] $*" | tee -a "$LOG"; }
say "=== waiting for pineapple fastboot to retrieve A2m staged log ==="
for i in $(seq 1 900); do
  MODE=$(timeout 8 $FB getvar product 2>&1 | grep -m1 '^product:' || true)
  if echo "$MODE" | grep -q 'pineapple'; then
    say "device ready: $MODE"
    timeout 30 $FB getvar result 2>&1 | tee -a "$LOG"
    timeout 120 $FB get_staged "$OUT" 2>&1 | tee -a "$LOG"
    SZ=$(stat -c %s "$OUT" 2>/dev/null || echo 0)
    say "FINAL LOG PATH=$OUT"
    say "FINAL LOG SIZE=$SZ"
    say "=== DONE ==="
    if [ "$SZ" -gt 1000 ]; then exit 0; else exit 3; fi
  fi
  A=$(timeout 5 $ADB get-state 2>/dev/null | tr -d '\r\n' || true)
  if [ "$A" = device ]; then
    say "adb device online, rebooting to bootloader"
    timeout 15 $ADB reboot bootloader 2>&1 | tee -a "$LOG" || true
  fi
  if [ $((i % 30)) -eq 0 ]; then
    say "[$i] waiting (fb=${MODE:-none}, adb=${A:-none})"
  fi
  sleep 2
done
say "TIMEOUT: device never appeared in pineapple fastboot"
exit 1
