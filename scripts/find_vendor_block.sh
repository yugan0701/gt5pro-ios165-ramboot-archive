#!/bin/bash
set -uo pipefail
ADB=/usr/local/bin/adb
"$ADB" start-server >/dev/null 2>&1 || true
echo "=== partitions ==="
timeout 20 "$ADB" shell cat /proc/partitions 2>&1 | head -120 || true
echo "=== dev block ==="
timeout 20 "$ADB" shell ls -l /dev/block 2>&1 | head -160 || true
echo "=== by-name dirs ==="
timeout 20 "$ADB" shell find /dev/block -maxdepth 3 -type l 2>/dev/null | head -120 || true
