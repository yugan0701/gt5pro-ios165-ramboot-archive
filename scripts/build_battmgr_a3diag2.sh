#!/bin/bash
# A3diag2: promote mailbox_send/scm/step_start diagnostics to tell() so step7's
# failure after RPMh is visible in the staged loader log.
set -uo pipefail
ROOT=/root/gt5pro-build/refs/HackiOS-Ace5
SRC=$ROOT/xnu-src/xnu-8796.121.2/bsd/dev/redwood_adsp.c
TS=$(date +%s)
BAK=$SRC.pre-a3diag2.$TS
OUT=/mnt/c/gt5boot/mach.ace5-battmgr
DOUT=$ROOT/out/giulia-kernel/mach.ace5-battmgr
LOG=/mnt/c/gt5boot/build-battmgr-a3diag2.log
PATCHOUT=/tmp/a3diag2_patch.out
: > "$LOG"

cp -a "$SRC" "$BAK"
echo "=== A3diag2 patch $(date) TS=$TS ===" | tee -a "$LOG"

python3 - "$SRC" > "$PATCHOUT" 2>&1 <<'PY'
import sys
p = sys.argv[1]
s = open(p).read()
regions = [
    ("/* A message to the always-on processor (Linux's qmp_send()), under the lock the Wi-Fi's start takes too. */",
     "/* ---- RPMh: the DSP's two rails, asked for while it boots ------------------------------------------------ */", "mailbox_send"),
    ("static int32_t\nscm(", "static uint32_t\nour_item_find(void)", "scm"),
    ("/* ---- step 7: the DSP, started ---------------------------------------------------------------------- */",
     "/* ---- step 8: GLINK's queues, looked at -------------------------------------------------------------- */", "step_start"),
]
total = 0
for start, end, label in regions:
    si = s.find(start)
    ei = s.find(end, si + 1)
    if si < 0 or ei < 0 or ei <= si:
        print("PATCH_FAIL %s markers not found: si=%d ei=%d" % (label, si, ei)); sys.exit(1)
    seg = s[si:ei]
    n = seg.count("printf(")
    if n == 0:
        print("PATCH_FAIL %s has no printf" % label); sys.exit(1)
    seg = seg.replace("printf(", "tell(")
    seg = seg.replace("sntell(", "snprintf(")
    s = s[:si] + seg + s[ei:]
    total += n
    print("PATCHED %s printf_to_tell=%d" % (label, n))
open(p, "w").write(s)
print("A3DIAG2_PATCH_OK total=%d" % total)
PY
prc=$?
cat "$PATCHOUT" | tee -a "$LOG"
if [ $prc -ne 0 ] || ! grep -q A3DIAG2_PATCH_OK "$PATCHOUT"; then
  echo "ERROR: diag2 patch failed; restoring $BAK" | tee -a "$LOG"
  cp -f "$BAK" "$SRC"
  exit 1
fi

cd "$ROOT" || exit 1
./xnu-build.sh -j"$(nproc)" -k >> "$LOG" 2>&1
rc=$?
echo "BUILD_RC=$rc" | tee -a "$LOG"
if grep -q "error:" "$LOG"; then
  echo "ERROR: compiler error; not installing stale kernel" | tee -a "$LOG"
  grep -n "error:" "$LOG" | head -20 | tee -a "$LOG"
  cp -f "$BAK" "$SRC"
  exit 1
fi
K="$ROOT/xnu-src/xnu-8796.121.2/BUILD/obj/DEVELOPMENT_ARM64_BCM2837/mach.development.bcm2837"
if [ ! -f "$K" ]; then
  echo "ERROR: kernel not produced" | tee -a "$LOG"
  exit 1
fi
cp -f "$K" "$OUT"
cp -f "$K" "$DOUT"
bash /mnt/c/gt5boot/gen_payload_battmgr.sh | tee -a "$LOG"
sha256sum "$OUT" /mnt/c/gt5boot/run-payload.battmgr.bin | tee -a "$LOG"
strings "$OUT" | grep -m1 "Darwin Kernel Version" | tee -a "$LOG"
echo "A3DIAG2_DONE rc=$rc" | tee -a "$LOG"
exit 0
