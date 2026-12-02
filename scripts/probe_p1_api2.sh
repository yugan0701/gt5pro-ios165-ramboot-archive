#!/bin/bash
S=/root/gt5pro-build/refs/HackiOS-Ace5/xnu-src/xnu-8796.121.2

echo "=== 4. kalloc/kmem_alloc patterns in redwood_adsp.c + ath12k ==="
grep -n "kmem_alloc\|kalloc\|IOMalloc\|zalloc\|malloc" $S/bsd/dev/redwood_adsp.c | head -40

echo "=== 4b. ath12k DMA alloc usage ==="
grep -n "ace5_hw_dma_alloc\|ace5_hw_dma_map\|ml_vtophys\|kalloc\|IOMalloc" $S/bsd/dev/ace5_ath12k_board.c | head -40

echo "=== 5. redwood_adsp.c includes (first 110 lines) ==="
sed -n '1,110p' $S/bsd/dev/redwood_adsp.c

echo "=== 6. ml_io_map_unmappable decl ==="
sed -n '670,685p' $S/osfmk/arm/machine_routines.h

echo "=== 7. ml_vtophys arm64 impl ==="
sed -n '1930,1975p' $S/osfmk/arm64/machine_routines.c

echo "=== DONE ==="
