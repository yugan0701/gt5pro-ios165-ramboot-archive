#!/usr/bin/env python3
"""P2: explicitly ask the DSP for a 512-byte GPR intent (Meizu21's size) and use it when granted."""
import sys
p = sys.argv[1]
s = open(p).read()

# 1. Choose the normal single-packet path when a large enough intent exists.
old = "\t\tint e = n > 128 ? p2_glink_send_frag(p, n, 128) : glink_send(&glink.channel[CHANNEL_GPR], p, n);\n"
new = """\t\tint e;
\t\t{
\t\t\tstruct glink_channel *gc0 = &glink.channel[CHANNEL_GPR];
\t\t\tbool fits = false;

\t\t\tfor (unsigned i = 0; i < sizeof(gc0->their_intents) / sizeof(gc0->their_intents[0]); i++) {
\t\t\t\tif (gc0->their_intents[i].there && !gc0->their_intents[i].in_use && gc0->their_intents[i].size >= n) {
\t\t\t\t\tfits = true; break;
\t\t\t\t}
\t\t\t}
\t\t\te = fits ? glink_send(gc0, p, n) : p2_glink_send_frag(p, n, 128);
\t\t}
"""
assert old in s, "send choice not found"
s = s.replace(old, new, 1)

# 2. Before the first CLOSE_ALL, ask for a 512-byte intent and report what arrived.
old = """\t(void)p2_close_all();                   /* D315: start from a clean APM. */
"""
new = """\t/* Meizu21 configures adsp_apps with 512-byte intents; ours only offers 128. Ask for one
\t * explicitly (we saw the DSP ACK an intent request earlier), then report what is available. */
\tglink_say(GLINK_INTENT_REQUEST, (uint16_t)glink.channel[CHANNEL_GPR].ours, 512, NULL, 0);
\tfor (unsigned ms = 0; ms < 2000; ms++)
\t\tsleep_ms(1);
\t{
\t\tstruct glink_channel *gc = &glink.channel[CHANNEL_GPR];
\t\tuint32_t maxsize = 0, count = 0;

\t\tfor (unsigned i = 0; i < sizeof(gc->their_intents) / sizeof(gc->their_intents[0]); i++) {
\t\t\tif (gc->their_intents[i].there) {
\t\t\t\tcount++;
\t\t\t\tif (gc->their_intents[i].size > maxsize) maxsize = gc->their_intents[i].size;
\t\t\t}
\t\t}
\t\ttell("adsp: p2: after 512-byte intent request: %u intents, max size %u (answered %u granted %u)\\n",
\t\t    count, maxsize, gc->request_answered, gc->request_granted);
\t}
\t(void)p2_close_all();                   /* D315: start from a clean APM. */
"""
assert old in s, "close_all call not found"
s = s.replace(old, new, 1)

open(p, 'w').write(s)
print('P2_INTENT_PATCH_OK')
