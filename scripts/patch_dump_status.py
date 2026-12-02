#!/usr/bin/env python3
# Patch loader.c to dump the full GetChargingAction output structure.
# Goal: locate the real SOC field (word[2] was assumed from an all-100% dump).
import sys

p = "/root/gt5pro-build/refs/HackiOS-Ace5/xnuloader/loader.c"
s = open(p).read()

needle = '\tif (charger_shared.polls < 3 || (charger_shared.polls % 60) == 0) {\n'
if needle not in s:
    print("ERROR: print gate not found", file=sys.stderr)
    sys.exit(1)

dump = needle + (
    '\t\t/* DIAG: full GetChargingAction output to locate the real SOC field */\n'
    '\t\t{\n'
    '\t\t\tuint32_t *w = (uint32_t *)&status;\n'
    '\t\t\tprint("BATTERY_DUMP poll=%u:", charger_shared.polls);\n'
    '\t\t\tfor (int wi = 0; wi < 16; wi++) print(" %d", (int)w[wi]);\n'
    '\t\t\tprint("\\n");\n'
    '\t\t}\n'
)
s = s.replace(needle, dump, 1)
open(p, "w").write(s)
print("DUMP_PATCHED")
