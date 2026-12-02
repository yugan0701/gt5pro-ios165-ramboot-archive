#!/bin/bash
ADB=/usr/local/bin/adb
for d in /vendor/lib64 /vendor/lib /system/lib64 /system/vendor/lib64; do
  echo "=== $d ==="
  $ADB shell "ls $d 2>/dev/null" | tr -d '\r' | grep -iE 'audio|audioreach|q6apm|gpr|wsa|soundwire|spf' | head -80
done
