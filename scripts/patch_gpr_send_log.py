#!/usr/bin/env python3
import sys
p = sys.argv[1]
s = open(p).read()
old = """\tif (glink_send(&glink.channel[CHANNEL_GPR], p, n) != 0)
\t\treturn -2;
"""
new = """\t{
\t\tint e = glink_send(&glink.channel[CHANNEL_GPR], p, n);
\t\tif (e != 0) {
\t\t\ttell("adsp: gpr: send cmd %#x failed errno %d, packet %u bytes, intents %u/%u/%u/%u\\n", cmd, e, n,
\t\t\t    glink.channel[CHANNEL_GPR].their_intents[0].size, glink.channel[CHANNEL_GPR].their_intents[1].size,
\t\t\t    glink.channel[CHANNEL_GPR].their_intents[2].size, glink.channel[CHANNEL_GPR].their_intents[3].size);
\t\t\treturn -2;
\t\t}
\t}
"""
assert old in s
s = s.replace(old, new, 1)
open(p, 'w').write(s)
print('GPR_SEND_LOG_OK')
