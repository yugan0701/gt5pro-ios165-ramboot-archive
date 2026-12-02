#!/bin/bash
grep -nE 'kalloc_data|ml_vtophys|ml_io_map|IOBufferMemoryDescriptor|phys.*kalloc|contiguous' /root/gt5pro-build/refs/HackiOS-Ace5/xnu-src/xnu-8796.121.2/bsd/dev/redwood_adsp.c | head -100
echo '=== mic ==='
grep -nE 'kalloc_data|ml_vtophys|ml_io_map|IOBufferMemoryDescriptor|contiguous' /root/gt5pro-build/refs/HackiOS-Ace5/xnu-src/xnu-8796.121.2/bsd/dev/redwood_mic.c | head -100
