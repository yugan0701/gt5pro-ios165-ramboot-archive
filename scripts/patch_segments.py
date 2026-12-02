#!/usr/bin/env python3
import os, time
p = "/root/gt5pro-build/refs/HackiOS-Ace5/xnu-src/xnu-8796.121.2/bsd/dev/redwood_adsp.c"
os.system(f"cp -a {p} {p}.pre-segments.{int(time.time())}")
s = open(p).read()
old = "#define MAX_SEGMENTS            48"
new = "#define MAX_SEGMENTS            64"
assert old in s, "MAX_SEGMENTS 48 not found"
open(p, "w").write(s.replace(old, new, 1))
print("MAX_SEGMENTS 48->64 patched")
