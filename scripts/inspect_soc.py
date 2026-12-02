#!/usr/bin/env python3
p = "/root/gt5pro-build/refs/HackiOS-Ace5/xnuloader/loader.c"
lines = open(p).read().split("\n")
print("=== soc_from_voltage ===")
for i, l in enumerate(lines, 1):
    if "soc_from_voltage" in l:
        for j in range(max(1, i - 2), min(len(lines), i + 22) + 1):
            print(j, lines[j - 1])
        break
print("\n=== SOC gate 1138-1162 ===")
for j in range(1138, 1163):
    print(j, lines[j - 1])
