#!/bin/bash
S=/root/gt5pro-build/refs/HackiOS-Ace5/xnu-src/xnu-8796.121.2/bsd/dev/redwood_adsp.c
echo "=== tell def ==="
grep -n 'tell(' "$S" | head -8
echo "=== boot arg parsing examples ==="
grep -n 'PE_parse_boot_argn' "$S" | head -20
echo "=== whole_thread / steps / battmgr_start ==="
grep -n 'whole_thread\|steps_over\|battmgr_start\|step_apr\|dsp_started' "$S" | tail -25
echo "=== ml_io_map_unmappable ==="
grep -n 'ml_io_map_unmappable' "$S" | head -8
echo "=== steps marker ==="
grep -n 'the steps, and their end' "$S"
