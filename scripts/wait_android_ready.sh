#!/bin/bash
ADB=/usr/local/bin/adb
for i in $(seq 1 60); do
  S=$(timeout 3 $ADB get-state 2>/dev/null | tr -d '\r\n')
  if [ "$S" = device ]; then
    echo "ANDROID_READY after ${i}s"
    $ADB devices
    exit 0
  fi
  sleep 1
done
echo NOT_READY
timeout 8 /usr/local/bin/fastboot devices 2>&1 || true
