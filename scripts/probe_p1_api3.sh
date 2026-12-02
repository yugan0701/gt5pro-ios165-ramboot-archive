#!/bin/bash
S=/root/gt5pro-build/refs/HackiOS-Ace5/xnu-src/xnu-8796.121.2

echo "=== 1. PAGE_SIZE on arm64 ==="
grep -rn "define PAGE_SIZE" $S/osfmk/arm64 $S/osfmk/arm $S/bsd/arm64 2>/dev/null | head -20

echo "=== 2. kmem_alloc usage context (1505-1540, 1610-1645) ==="
sed -n '1515,1545p' $S/bsd/dev/redwood_adsp.c
echo "---"
sed -n '1615,1645p' $S/bsd/dev/redwood_adsp.c

echo "=== 3. is SmmuTakeover.h included anywhere in HackiOS bsd/dev? ==="
grep -rn "SmmuTakeover.h" $S/bsd/dev 2>/dev/null | head -20

echo "=== 3b. redwood_adsp.c file extension / compile as C or C++ ==="
grep -rn "redwood_adsp" $S/bsd/dev/Makefile* $S/bsd/conf* 2>/dev/null | head -10
find $S -name "*.mk" -o -name "Makefile" 2>/dev/null | xargs grep -l "redwood_adsp" 2>/dev/null | head -10

echo "=== 4. current source hash + P0 probe present? ==="
sha256sum $S/bsd/dev/redwood_adsp.c
grep -n "smmu_diag\|smmudiag\|P0:" $S/bsd/dev/redwood_adsp.c | head -20

echo "=== DONE ==="
