#!/usr/bin/env python3
import sys
p = sys.argv[1]
s = open(p).read()
marker = "static void\ngpr_begin_raw(uint8_t *p, uint32_t *n, uint32_t src, uint32_t dst, uint32_t opcode)\n{"
assert marker in s
s = s.replace(marker, "static void gpr_put(uint8_t *, uint32_t *, uint32_t);\n\n" + marker, 1)
open(p, 'w').write(s)
print('GPR_OOB_FORWARD_OK')
