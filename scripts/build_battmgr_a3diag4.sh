#!/bin/bash
# A3diag4: re-ring the AOP doorbell while waiting for it to take the QMP message.
set -uo pipefail
ROOT=/root/gt5pro-build/refs/HackiOS-Ace5
SRC=$ROOT/xnu-src/xnu-8796.121.2/bsd/dev/redwood_adsp.c
TS=$(date +%s)
BAK=$SRC.pre-a3diag4.$TS
OUT=/mnt/c/gt5boot/mach.ace5-battmgr
DOUT=$ROOT/out/giulia-kernel/mach.ace5-battmgr
LOG=/mnt/c/gt5boot/build-battmgr-a3diag4.log
PATCHOUT=/tmp/a3diag4_patch.out
: > "$LOG"

cp -a "$SRC" "$BAK"
echo "=== A3diag4 patch $(date) TS=$TS ===" | tee -a "$LOG"

python3 - "$SRC" > "$PATCHOUT" 2>&1 <<'PY'
import sys
p = sys.argv[1]
s = open(p).read()
old = '''	ring_aop();
	if (!mailbox_wait(our_box, 0, 5000)) {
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
new = '''	settle();
	ring_aop();
	bool taken = false;
	for (unsigned ms = 0; ms < 5000; ms += 50) {
		if (rd(aoss.base + our_box) == 0) {
			taken = true;
			break;
		}
		if ((ms % 250) == 0) {
			ring_aop();
		}
		sleep_us(50);
	}
	if (!taken) {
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
    print("PATCH_FAIL mailbox wait block not found"); sys.exit(1)
s = s.replace(old, new, 1)
open(p, "w").write(s)
print("A3DIAG4_PATCH_OK")
PY
prc=$?
cat "$PATCHOUT" | tee -a "$LOG"
if [ $prc -ne 0 ] || ! grep -q A3DIAG4_PATCH_OK "$PATCHOUT"; then
  echo "ERROR: diag4 patch failed; restoring $BAK" | tee -a "$LOG"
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
echo "A3DIAG4_DONE rc=$rc" | tee -a "$LOG"
exit 0
