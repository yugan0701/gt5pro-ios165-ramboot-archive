#!/usr/bin/env python3
# A6 fix: restore the AOP mailbox redial that A4's clean rebuild dropped.
# AOP only accepts the load_state=on message after repeated doorbells; the
# stock 1s single-ring mailbox_wait times out, so DSP never gets power-on.
# Promote the diagnostics to tell() so the loader log shows the outcome.
import sys, shutil, time

SRC = "/root/gt5pro-build/refs/HackiOS-Ace5/xnu-src/xnu-8796.121.2/bsd/dev/redwood_adsp.c"
s = open(SRC, encoding="utf-8").read()

old = '''	ring_aop();
	if (!mailbox_wait(our_box, 0, 1000)) {
		printf("adsp: %u: THE ALWAYS-ON PROCESSOR DOES NOT TAKE THE MESSAGE within a second; it is taken back\\n", step);
		wr(aoss.base + our_box, 0);
		goto out;
	}
	printf("adsp: %u: the always-on processor has taken it\\n", step);'''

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
	}
	tell("adsp: %u: the always-on processor has taken it\\n", step);'''

n = s.count(old)
if n != 1:
    print("FAIL: expected 1 mailbox_wait block, found %d" % n)
    # show what is there
    i = s.find("ring_aop();")
    print("context:", repr(s[i:i+500]))
    sys.exit(1)

bak = SRC + ".pre-a6." + str(int(time.time()))
shutil.copy2(SRC, bak)
s = s.replace(old, new, 1)
open(SRC, "w", encoding="utf-8").write(s)
print("PATCHED A6 mailbox redial, backup=%s" % bak)
