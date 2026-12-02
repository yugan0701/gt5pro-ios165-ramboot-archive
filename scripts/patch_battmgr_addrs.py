#!/usr/bin/env python3
"""Restore pineapple ADSP platform addresses verified by A2d-k runs (were reverted after A2)."""
p = "/root/gt5pro-build/refs/HackiOS-Ace5/xnu-src/xnu-8796.121.2/bsd/dev/redwood_adsp.c"
s = open(p).read()

repls = [
    # SMEM physical: A2d log showed partition at 0x81e9f000 with SMEM_PHYS 0x81d00000
    ("#define SMEM_PHYS               0x80900000UL",
     "#define SMEM_PHYS               0x81d00000UL"),
    ("(0x80900000), and its items", "(0x81d00000), and its items"),
    ("(0x80900000, 2 MB: memory, not registers)", "(0x81d00000, 2 MB: memory, not registers)"),
    # ADSP memory region: pineapple adspslpi_region@9df00000 (A2d verified entry point)
    ("#define ADSP_MEMORY             0x86700000u",
     "#define ADSP_MEMORY             0x9df00000u"),
    ("(0x86700000, 64 MB: memory of nobody's", "(0x9df00000, 64 MB: memory of nobody's"),
    # IPCC already 0x406000 from earlier patch (keep)
]

for old, new in repls:
    n = s.count(old)
    if n == 0:
        print("WARN: not found (may already applied):", old[:60])
    else:
        s = s.replace(old, new)
        print(f"replaced x{n}: {old[:55]}")
open(p, "w").write(s)
print("DONE")
