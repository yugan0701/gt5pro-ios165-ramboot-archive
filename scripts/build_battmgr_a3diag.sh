#!/bin/bash
# A3diag: A3 RPMh v3 kernel with rail/RPMh diagnostics promoted to tell() so
# they land in the staged loader log (adsp=1 sets quiet=true for printf()).
set -uo pipefail
ROOT=/root/gt5pro-build/refs/HackiOS-Ace5
SRC=$ROOT/xnu-src/xnu-8796.121.2/bsd/dev/redwood_adsp.c
TS=$(date +%s)
BAK=$SRC.pre-a3diag.$TS
OUT=/mnt/c/gt5boot/mach.ace5-battmgr
DOUT=$ROOT/out/giulia-kernel/mach.ace5-battmgr
LOG=/mnt/c/gt5boot/build-battmgr-a3diag.log
PATCHOUT=/tmp/a3diag_patch.out
: > "$LOG"

cp -a "$SRC" "$BAK"
echo "=== A3diag patch $(date) TS=$TS ===" | tee -a "$LOG"
echo "backup: $BAK" | tee -a "$LOG"

python3 - "$SRC" > "$PATCHOUT" 2>&1 <<'PY'
import sys
p = sys.argv[1]
s = open(p).read()
start = "/* The level position RPMh takes for that rail and level; -1: not found. */"
end = "/* ---- step 1: the shared memory --------------------------------------------------------------------- */"
si = s.find(start)
ei = s.find(end)
if si < 0 or ei < 0 or ei <= si:
    print("PATCH_FAIL rails region not found: si=%d ei=%d" % (si, ei)); sys.exit(1)
seg = s[si:ei]
n = seg.count("printf(")
if n == 0:
    print("PATCH_FAIL no printf in rails region"); sys.exit(1)
seg = seg.replace("printf(", "tell(")
seg = seg.replace("sntell(", "snprintf(")   # do not rename snprintf()
s = s[:si] + seg + s[ei:]
open(p, "w").write(s)
print("A3DIAG_PATCH_OK printf_to_tell=%d" % n)
PY
prc=$?
cat "$PATCHOUT" | tee -a "$LOG"
if [ $prc -ne 0 ] || ! grep -q A3DIAG_PATCH_OK "$PATCHOUT"; then
  echo "ERROR: diag patch failed; restoring $BAK" | tee -a "$LOG"
  cp -f "$BAK" "$SRC"
  exit 1
fi
grep -n "tell(\"adsp: %u: RPMh has\|tell(\"adsp: %u: RSC major\|tell(\"adsp: %u: RPMh %s\|tell(\"adsp: %u: no idle TCS" "$SRC" | tee -a "$LOG"

cd "$ROOT" || exit 1
./xnu-build.sh -j"$(nproc)" -k >> "$LOG" 2>&1
rc=$?
echo "BUILD_RC=$rc" | tee -a "$LOG"
if grep -q "error:" "$LOG"; then
  echo "ERROR: compiler error; not installing stale kernel" | tee -a "$LOG"
  grep -n "error:" "$LOG" | head -20 | tee -a "$LOG"
  exit 1
fi
K="$ROOT/xnu-src/xnu-8796.121.2/BUILD/obj/DEVELOPMENT_ARM64_BCM2837/mach.development.bcm2837"
if [ ! -f "$K" ]; then
  echo "ERROR: kernel not produced" | tee -a "$LOG"
  exit 1
fi
cp -f "$K" "$OUT"
cp -f "$K" "$DOUT"
sha256sum "$OUT" "$DOUT" | tee -a "$LOG"
strings "$OUT" | grep -m1 "Darwin Kernel Version" | tee -a "$LOG"
strings "$OUT" | grep -c "RSC major\|no idle TCS\|RPMh has" | tee -a "$LOG"

# Regenerate the final battmgr payload with the diagnostic kernel.
bash /mnt/c/gt5boot/gen_payload_battmgr.sh | tee -a "$LOG"
strings /mnt/c/gt5boot/run-payload.battmgr.bin | grep -m1 "Darwin Kernel Version" | tee -a "$LOG"
sha256sum /mnt/c/gt5boot/run-payload.battmgr.bin | tee -a "$LOG"
echo "A3DIAG_DONE rc=$rc" | tee -a "$LOG"
exit 0
