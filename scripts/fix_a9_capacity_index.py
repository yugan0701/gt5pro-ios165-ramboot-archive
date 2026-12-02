#!/usr/bin/env python3
# A9 fix: on GT5 Pro (dual-cell, pineapple) the fuel gauge's SOC is battmgr
# battery property 31 = 81, matching Android dumpsys battery level:81 exactly.
# Property 4 = 7500 was the D63 (Meizu21) capacity index and reads 75.x here,
# so iOS showed 75% while Android says 81%. Property 31 is an integer percent,
# so scale x100 into percent_hundredths.
import sys, shutil, time
SRC = "/root/gt5pro-build/refs/HackiOS-Ace5/xnu-src/xnu-8796.121.2/bsd/dev/redwood_adsp.c"
s = open(SRC, encoding="utf-8").read()

edits = [
    ("#define BATT_CAPACITY           4", "#define BATT_CAPACITY           31"),
    ("\t\t\tb.percent_hundredths = (int32_t)capacity;",
     "\t\t\tb.percent_hundredths = (int32_t)capacity * 100;   /* A9: GT5 Pro property 31 is an integer percent */"),
]
for old, new in edits:
    n = s.count(old)
    if n != 1:
        print("FAIL: expected 1 occurrence, found %d: %r" % (n, old)); sys.exit(1)
    s = s.replace(old, new, 1)
bak = SRC + ".pre-a9." + str(int(time.time()))
shutil.copy2(SRC, bak)
open(SRC, "w", encoding="utf-8").write(s)
print("PATCHED A9 capacity index 4->31, x100, backup=%s" % bak)
