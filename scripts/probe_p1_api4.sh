#!/bin/bash
S=/root/gt5pro-build/refs/HackiOS-Ace5/xnu-src/xnu-8796.121.2

echo "=== 1. PAGE_SIZE definition search broad ==="
grep -rn "PAGE_SIZE.*16384\|PAGE_SIZE.*0x4000\|define.*PAGE_SIZE" $S/osfmk/arm64 $S/osfmk/arm $S/bsd/arm $S/libkern 2>/dev/null | head -30
grep -rn "PAGE_SHIFT" $S/osfmk/arm64/vm_param.h $S/osfmk/arm/vm_param.h 2>/dev/null | head -20

echo "=== 2. kmem_alloc page usage: is 4096 or PAGE_SIZE used for SMMU-related alloc in ace5_wifi_hw.cpp ==="
grep -n "kmem_alloc\|4096\|PAGE_SIZE\|kvtophys\|ml_vtophys\|contig" $S/bsd/dev/ace5_wifi_hw.cpp 2>/dev/null | head -50

echo "=== 3. how wifi allocates its SMMU page table (the real reference for C++/C kernel) ==="
grep -n "planUfsSmmu\|configureUfsSmmu\|tabP\|l3\|l2\|mapUfs\|0x10000000" $S/bsd/dev/ace5_wifi_hw.cpp 2>/dev/null | head -60

echo "=== DONE ==="
