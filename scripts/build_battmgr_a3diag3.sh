#!/bin/bash
# A3diag3: longer AOP mailbox-send timeout + full mailbox state dump on failure.
set -uo pipefail
ROOT=/root/gt5pro-build/refs/HackiOS-Ace5
SRC=$ROOT/xnu-src/xnu-8796.121.2/bsd/dev/redwood_adsp.c
TS=$(date +%s)
BAK=$SRC.pre-a3diag3.$TS
OUT=/mnt/c/gt5boot/mach.ace5-battmgr
DOUT=$ROOT/out/giulia-kernel/mach.ace5-battmgr
LOG=/mnt/c/gt5boot/build-battmgr-a3diag3.log
PATCHOUT=/tmp/a3diag3_patch.out
: > "$LOG"

cp -a "$SRC" "$BAK"
echo "=== A3diag3 patch $(date) TS=$TS ===" | tee -a "$LOG"

python3 - "$SRC" > "$PATCHOUT" 2>&1 <<'PY'
import sys
p = sys.argv[1]
s = open(p).read()
old = '''	if (!mailbox_wait(our_box, 0, 1000)) {
		tell("adsp: %u: THE ALWAYS-ON PROCESSOR DOES NOT TAKE THE MESSAGE within a second; it is taken back\\n", step);
		wr(aoss.base + our_box, 0);
		goto out;
	}'''
new = '''	if (!mailbox_wait(our_box, 0, 5000)) {
		tell("adsp: %u: THE ALWAYS-ON PROCESSOR DOES NOT TAKE THE MESSAGE within five seconds; it is taken back\\n", step);
		tell("adsp: %u: mailbox state: magic %#x version %#x our link %#x ack %#x our channel %#x their channel %#x ack %#x box %#x size %#x length %#x ipcc received %#x\\n",
		    step, get(&aoss, "magic", QMP_MAGIC), get(&aoss, "version", QMP_VERSION), get(&aoss, "our link", QMP_OUR_LINK),
		    get(&aoss, "our link, seen by them", QMP_OUR_LINK_ACK), get(&aoss, "our channel", QMP_OUR_CHANNEL),
		    get(&aoss, "their channel", QMP_THEIR_CHANNEL), get(&aoss, "our channel, seen by them", QMP_OUR_CHANNEL_ACK),
		    get(&aoss, "our mailbox", QMP_OUR_BOX), get(&aoss, "our mailbox's size", QMP_OUR_BOX_SIZE),
		    rd(aoss.base + our_box), rd(ipcc.base + IPCC_RECEIVED));
		wr(aoss.base + our_box, 0);
		goto out;
	}'''
if old not in s:
    print("PATCH_FAIL mailbox timeout block not found"); sys.exit(1)
s = s.replace(old, new, 1)
open(p, "w").write(s)
print("A3DIAG3_PATCH_OK")
PY
prc=$?
cat "$PATCHOUT" | tee -a "$LOG"
if [ $prc -ne 0 ] || ! grep -q A3DIAG3_PATCH_OK "$PATCHOUT"; then
  echo "ERROR: diag3 patch failed; restoring $BAK" | tee -a "$LOG"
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
cp -f "$K" "$OUT"
cp -f "$K" "$DOUT"
bash /mnt/c/gt5boot/gen_payload_battmgr.sh | tee -a "$LOG"
sha256sum "$OUT" /mnt/c/gt5boot/run-payload.battmgr.bin | tee -a "$LOG"
strings "$OUT" | grep -m1 "Darwin Kernel Version" | tee -a "$LOG"
echo "A3DIAG3_DONE rc=$rc" | tee -a "$LOG"
exit 0
