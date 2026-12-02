#!/usr/bin/env python3
# A5 fix: rail_position() returned the top rail index for level=0xffffu but
# forgot to set *address, so rails() saw addresses[r]==0 and bailed out with
# "no position for lcx.lvl at level 65535". Set the address on the top-index
# path, mirroring the exact-match path.
import sys, shutil, time

SRC = "/root/gt5pro-build/refs/HackiOS-Ace5/xnu-src/xnu-8796.121.2/bsd/dev/redwood_adsp.c"
s = open(SRC, encoding="utf-8").read()

old = "\t\t\treturn level >= 0xffffu ? last : -1;"
new = ("\t\t\tif (level >= 0xffffu && last >= 0) {\n"
       "\t\t\t\t*address = entry[i].address;\n"
       "\t\t\t\treturn last;\n"
       "\t\t\t}\n"
       "\t\t\treturn -1;")

n = s.count(old)
if n != 1:
    print("FAIL: expected 1 occurrence of the top-index return, found %d" % n)
    sys.exit(1)

bak = SRC + ".pre-a5." + str(int(time.time()))
shutil.copy2(SRC, bak)
s = s.replace(old, new)
open(SRC, "w", encoding="utf-8").write(s)
print("PATCHED A5 rail address, backup=%s" % bak)
print("verify:", [l for l in s.splitlines() if "0xffffu && last" in l or "level >= 0xffffu" in l])
