#!/usr/bin/env python3
import sys
p = sys.argv[1]
s = open(p).read()
s = s.replace('GRAPH_OPEN one I2S sink module 0x0700100A (no data)',
              'GRAPH_OPEN one I2S sink module 0x0700100A (type-only container, no data)', 1)

old = """\tgpr_param(p, &n, 1, 0x08001000, 64);
\tgpr_put(p, &n, 1); gpr_put(p, &n, 0x5001); gpr_put(p, &n, 4);
\tgpr_put(p, &n, 0x08001011); gpr_put(p, &n, 8); gpr_put(p, &n, 1); gpr_put(p, &n, 0x0B001001);
\tgpr_put(p, &n, 0x08001012); gpr_put(p, &n, 4); gpr_put(p, &n, 4);
\tgpr_put(p, &n, 0x08001013); gpr_put(p, &n, 4); gpr_put(p, &n, 8192);
\tgpr_put(p, &n, 0x08001014); gpr_put(p, &n, 4); gpr_put(p, &n, 2);
\tgpr_pad8(p, &n);
"""
new = """\tgpr_param(p, &n, 1, 0x08001000, 32);
\tgpr_put(p, &n, 1); gpr_put(p, &n, 0x5001); gpr_put(p, &n, 1);
\tgpr_put(p, &n, 0x08001011); gpr_put(p, &n, 8); gpr_put(p, &n, 1); gpr_put(p, &n, 0x0B001001);
\tgpr_pad8(p, &n);
"""
assert old in s
s = s.replace(old, new, 1)

old = """\tgpr_param(p, &n, 1, 0x08001004, 8);
\tgpr_put(p, &n, 0);
\tgpr_pad8(p, &n);
"""
assert old in s
s = s.replace(old, '', 1)

old = """\tgpr_finish(p, n);
\tst = gpr_send_cmd(p, n, 0x01001000);
"""
new = """\tgpr_finish(p, n);
\ttell("adsp: gpr: GRAPH_OPEN packet %u bytes\\n", n);
\tst = gpr_send_cmd(p, n, 0x01001000);
"""
assert old in s
s = s.replace(old, new, 1)

open(p, 'w').write(s)
print('GPR_GRAPH_SHRUNK')
