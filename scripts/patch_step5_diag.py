#!/usr/bin/env python3
"""Make step_image diagnostics visible in the loader log."""
p = "/root/gt5pro-build/refs/HackiOS-Ace5/xnu-src/xnu-8796.121.2/bsd/dev/redwood_adsp.c"
s = open(p).read()

changes = [
    ('printf("adsp: %u: a segment that does not begin and end at a multiple of eight bytes: not written\\n", step);',
     'tell("adsp: %u: a segment that does not begin and end at a multiple of eight bytes: not written\\n", step);'),
    ('printf("adsp: %u: %u segments, %llu bytes written and %llu cleared; read back, %llu words of eight bytes differ\\n", step,',
     'tell("adsp: %u: %u segments, %llu bytes written and %llu cleared; read back, %llu words of eight bytes differ\\n", step,'),
]
for old, new in changes:
    if old in s:
        s = s.replace(old, new, 1)
        print("converted:", old[:70])
    else:
        print("WARN not found:", old[:70])
open(p, "w").write(s)
print("STEP5_DIAG_PATCHED")
