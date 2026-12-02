#!/bin/bash
F=/root/gt5pro-build/refs/HackiOS-Ace5/xnu-src/xnu-8796.121.2/bsd/dev/redwood_adsp.c
echo "=== source gpr/glink/smmu anchors ==="
grep -n 'GPR\|gpr\|GLINK\|glink\|adsp_apps\|smmu_takeover\|battmgr_start\|the steps' "$F" | head -240
echo "=== P1 log gpr/graph ==="
grep -a 'gpr\|GPR\|graph\|GRAPH' /mnt/c/gt5boot/final-join.p1.log | tail -100
echo "=== DONE ==="
