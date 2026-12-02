#!/usr/bin/env python3
import sys
p = sys.argv[1]
s = open(p).read()

old = """\tgranted = c->request_granted;
\tlck_mtx_unlock(&glink_lock);
\ttell("adsp: gpr: explicit %u-byte intent request -> %s\\n", size, granted ? "granted" : "refused");
\treturn granted;
"""
new = """\tgranted = c->request_granted;
\tlck_mtx_unlock(&glink_lock);
\ttell("adsp: gpr: explicit %u-byte intent request -> %s\\n", size, granted ? "granted" : "refused");
\tif (granted) {
\t\tsleep_ms(100);
\t\tlck_mtx_lock(&glink_lock);
\t\tglink_pump();
\t\tfor (unsigned n = 0; n < 8; n++)
\t\t\ttell("adsp: gpr: intent[%u] there %u in_use %u size %u id %u\\n", n,
\t\t\t    c->their_intents[n].there, c->their_intents[n].in_use, c->their_intents[n].size, c->their_intents[n].id);
\t\tlck_mtx_unlock(&glink_lock);
\t}
\treturn granted;
"""
assert old in s
s = s.replace(old, new, 1)

old = """\t\t\ttell("adsp: gpr: send cmd %#x failed errno %d, packet %u bytes, intents %u/%u/%u/%u\\n", cmd, e, n,
\t\t\t    glink.channel[CHANNEL_GPR].their_intents[0].size, glink.channel[CHANNEL_GPR].their_intents[1].size,
\t\t\t    glink.channel[CHANNEL_GPR].their_intents[2].size, glink.channel[CHANNEL_GPR].their_intents[3].size);
"""
new = """\t\t\ttell("adsp: gpr: send cmd %#x failed errno %d, packet %u bytes\\n", cmd, e, n);
\t\t\tfor (unsigned k = 0; k < 8; k++)
\t\t\t\ttell("adsp: gpr: tx intent[%u] there %u in_use %u size %u id %u\\n", k,
\t\t\t\t    glink.channel[CHANNEL_GPR].their_intents[k].there, glink.channel[CHANNEL_GPR].their_intents[k].in_use,
\t\t\t\t    glink.channel[CHANNEL_GPR].their_intents[k].size, glink.channel[CHANNEL_GPR].their_intents[k].id);
"""
assert old in s
s = s.replace(old, new, 1)
open(p, 'w').write(s)
print('GPR_INTENT_DEBUG_OK')
