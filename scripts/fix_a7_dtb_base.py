#!/usr/bin/env python3
# A7 fix: the a2d adsp_dtb.mdt links its load segment at 0x9de80000 (same as
# Meizu21's kDtbBase). PAS_MEM_SETUP(0x24) rejected 0xa2600000 with 0xffcfffba.
# Use the firmware's own link address, which also sits inside the phone's
# adspslpi_region (0x9d400000..0x9f620000).
import sys, shutil, time
SRC = "/root/gt5pro-build/refs/HackiOS-Ace5/xnu-src/xnu-8796.121.2/bsd/dev/redwood_adsp.c"
s = open(SRC, encoding="utf-8").read()
old = "#define DTB_MEMORY              0xa2600000u"
new = "#define DTB_MEMORY              0x9de80000u"
n = s.count(old)
if n != 1:
    print("FAIL: expected 1 DTB_MEMORY define, found %d" % n); sys.exit(1)
bak = SRC + ".pre-a7." + str(int(time.time()))
shutil.copy2(SRC, bak)
s = s.replace(old, new, 1)
open(SRC, "w", encoding="utf-8").write(s)
print("PATCHED A7 DTB base -> 0x9de80000, backup=%s" % bak)
