#!/usr/bin/env python3
"""P2: restore the mandatory empty connections block in GRAPH_OPEN (Meizu21 D320 block 8)."""
import sys
p = sys.argv[1]
s = open(p).read()
old = """\t/* no connections. */
\tp2_finish(p, *n);
"""
new = """\t/* zero connections, but the block itself is part of D320's packet. */
\tp2_param(p, n, 1, 0x08001004, 8);
\tp2_put(p, n, 0);
\tp2_pad8(p, n);
\tp2_finish(p, *n);
"""
assert old in s, "connections site not found"
s = s.replace(old, new, 1)
open(p, 'w').write(s)
print('P2_CONN_PATCH_OK')
