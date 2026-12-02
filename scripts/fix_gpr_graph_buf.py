#!/usr/bin/env python3
import sys
p = sys.argv[1]
s = open(p).read()
old = "gpr_graph_open_probe(void)\n{\n\tuint8_t p[256];"
new = "gpr_graph_open_probe(void)\n{\n\tuint8_t p[512];"
assert old in s
s = s.replace(old, new, 1)
open(p, 'w').write(s)
print('GPR_GRAPH_BUF_FIXED')
