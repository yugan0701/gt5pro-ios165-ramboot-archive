#!/usr/bin/env python3
p = "/root/gt5pro-build/refs/HackiOS-Ace5/xnuloader/loader.c"
lines = open(p).read().split("\n")

print("=== loader_return_after refs ===")
for i, l in enumerate(lines, 1):
    if "loader_return_after" in l:
        print(i, l)

print("\n=== 2305-2360 ===")
for i in range(2305, min(2360, len(lines) + 1)):
    print(i, lines[i - 1])
