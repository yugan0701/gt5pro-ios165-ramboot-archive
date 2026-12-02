#!/bin/bash
# Build the P2 D320 graph probe kernel into a separate output.
set -uo pipefail
ROOT=/root/gt5pro-build/refs/HackiOS-Ace5
SRC=$ROOT/xnu-src/xnu-8796.121.2/bsd/dev/redwood_adsp.c
OUT=/mnt/c/gt5boot/mach.ace5-p2graph
KOUT=$ROOT/out/giulia-kernel/mach.ace5-p2graph
LOG=/mnt/c/gt5boot/build-p2.log
BIN=$ROOT/xnu-src/xnu-8796.121.2/BUILD/obj/DEVELOPMENT_ARM64_BCM2837/mach.development.bcm2837
: > "$LOG"
echo "=== P2 graph-probe build $(date) ===" | tee -a "$LOG"
sha256sum "$SRC" | tee -a "$LOG"
grep -n 'graphp2\|p2_probe\|CHANNEL_GPR\|smmutakeover' "$SRC" | tee -a "$LOG"
BEFORE=0
[ -f "$BIN" ] && BEFORE=$(stat -c %Y "$BIN")
cd "$ROOT" || exit 1
./xnu-build.sh -j"$(nproc)" -k >> "$LOG" 2>&1
rc=$?
echo "BUILD_RC=$rc" | tee -a "$LOG"
grep -inE 'error:|fatal error|undefined symbol|ld: |cannot find' "$LOG" | head -80 | tee -a "$LOG"
AFTER=0
[ -f "$BIN" ] && AFTER=$(stat -c %Y "$BIN")
if [ "$AFTER" -le "$BEFORE" ] || [ ! -f "$BIN" ]; then
  echo "ERROR: kernel binary was not rebuilt (before=$BEFORE after=$AFTER)" | tee -a "$LOG"
  exit 1
fi
cp -f "$BIN" "$OUT"
cp -f "$BIN" "$KOUT"
sha256sum "$OUT" "$KOUT" | tee -a "$LOG"
echo "BUILD_DONE rc=$rc rebuilt=$AFTER" | tee -a "$LOG"
exit 0
