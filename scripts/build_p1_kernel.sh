#!/bin/bash
# Build the P1 apps-SMMU takeover kernel into a separate output.
set -uo pipefail
ROOT=/root/gt5pro-build/refs/HackiOS-Ace5
SRC=$ROOT/xnu-src/xnu-8796.121.2/bsd/dev/redwood_adsp.c
OUT=/mnt/c/gt5boot/mach.ace5-p1smmu
KOUT=$ROOT/out/giulia-kernel/mach.ace5-p1smmu
LOG=/mnt/c/gt5boot/build-p1.log
: > "$LOG"
echo "=== P1 smmutakeover build $(date) ===" | tee -a "$LOG"
sha256sum "$SRC" | tee -a "$LOG"
grep -n 'smmutakeover\|smmu_takeover\|smmudiag' "$SRC" | tee -a "$LOG"
cd "$ROOT" || exit 1
./xnu-build.sh -j"$(nproc)" -k >> "$LOG" 2>&1
rc=$?
echo "BUILD_RC=$rc" | tee -a "$LOG"
grep -inE 'error:|fatal error|undefined symbol|ld: |cannot find' "$LOG" | head -80 | tee -a "$LOG"
if grep -qE 'error:|fatal error|undefined symbol|ld: |cannot find' "$LOG"; then
  echo "COMPILE_ERRORS: not copying stale kernel" | tee -a "$LOG"
  exit 1
fi
K="$ROOT/xnu-src/xnu-8796.121.2/BUILD/obj/DEVELOPMENT_ARM64_BCM2837/mach.development.bcm2837"
if [ ! -f "$K" ]; then
  echo "ERROR: kernel not produced" | tee -a "$LOG"
  exit 1
fi
cp -f "$K" "$OUT"
cp -f "$K" "$KOUT"
sha256sum "$OUT" "$KOUT" | tee -a "$LOG"
echo "BUILD_DONE rc=$rc" | tee -a "$LOG"
exit 0
