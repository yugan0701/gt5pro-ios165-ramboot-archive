#!/usr/bin/env python3
import sys
p = sys.argv[1]
s = open(p).read()
old = "static void glink_reset(void);\n"
new = "static void glink_reset(void);\nstatic void gpr_input(const void *, uint32_t);\n"
assert old in s and "static void gpr_input(const void *, uint32_t);\n" not in s
s = s.replace(old, new, 1)
open(p, 'w').write(s)
print('GPR_FORWARD_OK')
