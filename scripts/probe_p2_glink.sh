#!/bin/bash
L=/mnt/c/gt5boot/final-join.p2.log
echo "=== glink lines around P2 ==="
grep -a -n "adsp: glink:\|adsp: p2:" "$L" | grep -a -B4 -A12 "p2:" | head -160
echo "=== all GPR-channel open/intent lines ==="
grep -a "adsp_apps\|INTENT_REQUEST\|intent" "$L" | tail -100
echo "=== glink_send errors near 109s ==="
grep -a "109\.7\|109\.6\|109\.8" "$L" | head -100
