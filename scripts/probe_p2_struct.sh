#!/bin/bash
F=/root/gt5pro-build/refs/HackiOS-Ace5/xnu-src/xnu-8796.121.2/bsd/dev/redwood_adsp.c
echo "=== channels / gpr symbols ==="
grep -n 'CHANNEL_\|gpr_seen\|gpr_opcode\|gpr_status\|GPR' "$F" | head -160
echo "=== around call site ==="
grep -n 'battmgr_start\|smmu_diag\|smmu_takeover\|the steps, and their end' "$F"
echo "=== context 3780-3840? ==="
grep -n 'adsp_main\|static void.*step\|kernel_thread' "$F" | tail -40
echo "=== last 180 lines ==="
tail -180 "$F"
