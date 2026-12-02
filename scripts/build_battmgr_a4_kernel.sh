#!/bin/bash
# A4 = source already patched by patch_battmgr_a4.py. Build and install only.
set -uo pipefail
ROOT=/root/gt5pro-build/refs/HackiOS-Ace5
SRC=$ROOT/xnu-src/xnu-8796.121.2/bsd/dev/redwood_adsp.c
OUT=/mnt/c/gt5boot/mach.ace5-battmgr
KOUT=$ROOT/out/giulia-kernel/mach.ace5-battmgr
LOG=/mnt/c/gt5boot/build-battmgr-a4.log
: > "$LOG"

echo "=== A4 build $(date) ===" | tee -a "$LOG"
sha256sum "$SRC" | tee -a "$LOG"
grep -n "PAS_DTB\|fw_split_hash\|step_dtb()\|rails(0xffffu)\|TrustZone keeps saying" "$SRC" | tee -a "$LOG"
cp -a "$OUT" "$OUT.bak.pre-a4.$(date +%s)" 2>/dev/null || true

cd "$ROOT" || exit 1
./xnu-build.sh -j"$(nproc)" -k >> "$LOG" 2>&1
rc=$?
echo "BUILD_RC=$rc" | tee -a "$LOG"
grep -inE 'error:|fatal error|undefined symbol|ld: |cannot find' "$LOG" | head -80 | tee -a "$LOG"

K="$ROOT/xnu-src/xnu-8796.121.2/BUILD/obj/DEVELOPMENT_ARM64_BCM2837/mach.development.bcm2837"
if [ ! -f "$K" ]; then
  echo "ERROR: kernel not produced" | tee -a "$LOG"
  exit 1
fi
cp -f "$K" "$OUT"
cp -f "$K" "$KOUT"
sha256sum "$OUT" "$KOUT" | tee -a "$LOG"
strings "$OUT" | grep -i "a2600000\|adsp_dtb\|PAS_DTB\|RSC major\|81c60000\|17a20000" | head -30 | tee -a "$LOG"
echo "BUILD_DONE rc=$rc" | tee -a "$LOG"
exit 0
