#!/bin/bash
ADB=/usr/local/bin/adb
pkill -9 -x adb 2>/dev/null || true
$ADB start-server >/dev/null 2>&1
for i in $(seq 1 60); do
  S=$(timeout 3 $ADB get-state 2>/dev/null | tr -d '\r\n' || true)
  if [ "$S" = "device" ]; then
    echo "=== ANDROID READY after ${i} ==="
    timeout 8 $ADB shell dumpsys battery 2>/dev/null | grep -i -E 'level:|status:|powered:|voltage:|scale:' | head -8
    echo "=== SYSFS ==="
    timeout 8 $ADB shell 'cat /sys/class/power_supply/battery/capacity 2>/dev/null; echo ---; cat /sys/class/power_supply/battery/status 2>/dev/null' 2>/dev/null
    exit 0
  fi
  sleep 2
done
echo "=== ANDROID NEVER CAME UP ==="
timeout 3 $ADB get-state 2>&1 || true
timeout 3 /usr/local/bin/fastboot getvar product 2>&1 | head -3
