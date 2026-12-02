#!/bin/bash
# Try read-only fastboot fetch of vendor partition to extract ADSP firmware.
set -uo pipefail
FB=/usr/local/bin/fastboot
ADB=/usr/local/bin/adb

"$ADB" start-server >/dev/null 2>&1 || true
timeout 20 "$ADB" reboot bootloader 2>&1 || true
for i in $(seq 1 40); do
  MODE=$(timeout 8 "$FB" getvar product 2>&1 | grep -m1 '^product:' || true)
  if echo "$MODE" | grep -q 'pineapple'; then
    echo "PINEAPPLE_READY"
    break
  fi
  sleep 3
done

echo "=== current-slot ==="
timeout 10 "$FB" getvar current-slot 2>&1 || true
echo "=== vendor sizes ==="
timeout 10 "$FB" getvar partition-size:vendor_a 2>&1 || true
timeout 10 "$FB" getvar partition-size:vendor_b 2>&1 || true
echo "=== fetch help ==="
timeout 10 "$FB" help 2>&1 | grep -i fetch | head -20 || true
