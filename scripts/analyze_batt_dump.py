#!/usr/bin/env python3
# Analyze BATTERY_DUMP lines: find which of the 16 words tracks real SOC (~80)
# and which words are static configuration constants.
import re, sys, os

p = sys.argv[1] if len(sys.argv) > 1 else r"C:\gt5boot\final-join.batt-dump.log"
d = open(p, "rb").read().decode("latin-1")
def clean(s): return re.sub(r"[^\x20-\x7e]", "", s)

dumps = []
for line in re.split(r"[\r\n]", d):
    c = clean(line)
    m = re.search(r"BATTERY_DUMP poll=(\d+):(.*)", c)
    if m:
        words = [int(x) for x in re.findall(r"-?\d+", m.group(2))]
        dumps.append((int(m.group(1)), words))

print("DUMP_COUNT", len(dumps))
if not dumps:
    sys.exit(0)

width = min(len(w) for _, w in dumps)
print("WORDS", width)
print()
print("=== 每次 dump 的 16 个字 ===")
for poll, w in dumps:
    print(f"poll={poll:3d}: " + " ".join(f"{x:6d}" for x in w[:width]))

print()
print("=== 按字段统计: 值序列 / 是否变化 ===")
for i in range(width):
    vals = [w[i] for _, w in dumps]
    uniq = sorted(set(vals))
    tag = "STATIC" if len(uniq) == 1 else "DYNAMIC"
    mark = "  <== ~80 candidate" if any(70 <= v <= 95 for v in vals) else ""
    print(f"word[{i:2d}] {tag:7s} vals={vals} uniq={uniq[:8]}{mark}")

print()
print("=== 同时打印 raw / SOC 行 ===")
for line in re.split(r"[\r\n]", d):
    c = clean(line)
    if "battery raw:" in c or "battery: SOC=" in c or "ANDROID_GROUND_TRUTH" in c:
        print(c[:220])
