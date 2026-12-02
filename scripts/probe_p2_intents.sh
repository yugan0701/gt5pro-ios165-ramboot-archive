#!/bin/bash
L=/mnt/c/gt5boot/final-join.p2.log
echo "=== glink intent rx lines (first 120) ==="
grep -a "adsp: glink:" "$L" | head -120
echo "=== lines mentioning adsp_apps ==="
grep -a "adsp_apps" "$L" | head -40
