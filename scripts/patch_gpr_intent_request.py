#!/usr/bin/env python3
import sys
p = sys.argv[1]
s = open(p).read()
marker = "static void\ngpr_graph_open_probe(void)\n{"
assert marker in s
helper = r'''static bool
gpr_request_intent(uint32_t size)
{
	struct glink_channel *c = &glink.channel[CHANNEL_GPR];
	bool granted;

	lck_mtx_lock(&glink_lock);
	c->request_answered = false;
	c->request_granted = false;
	glink_say(GLINK_INTENT_REQUEST, c->ours, size, NULL, 0);
	for (unsigned ms = 0; ms < 3000 && !c->request_answered; ms++) {
		glink_pump();
		lck_mtx_unlock(&glink_lock);
		sleep_ms(1);
		lck_mtx_lock(&glink_lock);
	}
	granted = c->request_granted;
	lck_mtx_unlock(&glink_lock);
	tell("adsp: gpr: explicit %u-byte intent request -> %s\n", size, granted ? "granted" : "refused");
	return granted;
}

'''
s = s.replace(marker, helper + marker, 1)

old = "\ttell(\"adsp: gpr: graph probe: GRAPH_OPEN one I2S sink module 0x0700100A (type-only container, no data)\\n\");\n"
new = old + "\tif (!gpr_request_intent(256))\n\t\tgpr_request_intent(512);\n"
assert old in s
s = s.replace(old, new, 1)
open(p, 'w').write(s)
print('GPR_INTENT_REQUEST_OK')
