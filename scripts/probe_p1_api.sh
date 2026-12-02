#!/bin/bash
# P1 API probe: ml_vtophys signature, page alloc, DMA helpers, redwood_adsp includes
S=/root/gt5pro-build/refs/HackiOS-Ace5/xnu-src/xnu-8796.121.2

echo "=== 1. ml_vtophys definition/declaration ==="
grep -rn "ml_vtophys" $S/osfmk $S/bsd 2>/dev/null | grep -iE "define|ppnum_t|addr64|extern|uint64_t ml_vtophys|ml_vtophys\(" | head -30

echo "=== 2. ml_vtophys usage in bsd/dev ==="
grep -rn "ml_vtophys" $S/bsd/dev 2>/dev/null | head -30

echo "=== 3. ace5_hw_dma_alloc impl (whole tree, C files) ==="
grep -rln "ace5_hw_dma_alloc" /root/gt5pro-build 2>/dev/null | head -20

echo "=== 4. kalloc/kmem_alloc page-aligned patterns in bsd/dev ==="
grep -rn "kmem_alloc\|kalloc\.aligned\|kalloc_data\|IOMalloc" $S/bsd/dev/redwood_adsp.c $S/bsd/dev/ace5_ath12k_board.c 2>/dev/null | head -30

echo "=== 5. redwood_adsp.c includes (first 60 lines) ==="
sed -n '1,60p' $S/bsd/dev/redwood_adsp.c

echo "=== 6. mapPhys / ml_io_map_unmappable semantics ==="
grep -rn "ml_io_map_unmappable" $S/osfmk $S/bsd 2>/dev/null | head -20

echo "=== DONE ==="
