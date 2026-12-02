#!/usr/bin/env python3
"""P2 diagnostic: report why glink_send refused the 240-byte GRAPH_OPEN packet."""
import sys
p = sys.argv[1]
s = open(p).read()
old = """\tif (glink_send(&glink.channel[CHANNEL_GPR], p, n) != 0) {
\t\ttell("adsp: p2: %s -> NOT SENT\\n", what);
\t\treturn -2;
\t}
"""
new = """\t{
\t\tint e = glink_send(&glink.channel[CHANNEL_GPR], p, n);

\t\tif (e != 0) {
\t\t\tstruct glink_channel *gc = &glink.channel[CHANNEL_GPR];

\t\t\ttell("adsp: p2: %s -> NOT SENT errno %d (open %u broken %u room %u, request answered %u granted %u)\\n",
\t\t\t    what, e, gc->open, glink.broken, glink_room(), gc->request_answered, gc->request_granted);
\t\t\tfor (unsigned i = 0; i < 8; i++) {
\t\t\t\ttell("adsp: p2: intent %u: there %u in_use %u size %u id %u\\n", i, gc->their_intents[i].there,
\t\t\t\t    gc->their_intents[i].in_use, gc->their_intents[i].size, gc->their_intents[i].id);
\t\t\t}
\t\t\treturn -2;
\t\t}
\t}
"""
assert old in s, "p2_send not found"
s = s.replace(old, new, 1)
open(p, 'w').write(s)
print('P2_DIAG_PATCH_OK')
