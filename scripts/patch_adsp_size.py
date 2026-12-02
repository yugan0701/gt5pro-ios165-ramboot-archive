#!/usr/bin/env python3
import os, time
p = "/root/gt5pro-build/refs/HackiOS-Ace5/xnu-src/xnu-8796.121.2/bsd/dev/redwood_adsp.c"
os.system(f"cp -a {p} {p}.pre-size.{int(time.time())}")
s = open(p).read()
old = "#define ADSP_MEMORY_SIZE        0x04000000u"
new = "#define ADSP_MEMORY_SIZE        0x05280000u"
assert old in s, "ADSP_MEMORY_SIZE 0x04000000 not found"
open(p, "w").write(s.replace(old, new, 1))
print("ADSP_MEMORY_SIZE 0x04000000 -> 0x05280000 patched")
