#!/bin/bash
ADB=/usr/local/bin/adb
FB=/usr/local/bin/fastboot

pkill -9 -x adb 2>/dev/null || true
$ADB start-server >/dev/null 2>&1

echo "=== ADB ==="
timeout 8 $ADB get-state 2>&1 || true
$ADB devices 2>&1 || true

echo "=== FASTBOOT ==="
timeout 15 $FB devices 2>&1 || true

echo "=== USB ==="
lsusb 2>/dev/null | grep -iE 'qualcomm|google|android|1d6b|05c6' || true

echo "=== WINDOWS PNP ==="
powershell.exe -NoProfile -Command "Get-PnpDevice -PresentOnly | Where-Object { \$_.FriendlyName -match 'Android|Qualcomm|9008|Fastboot|ADB|RMX' -or \$_.InstanceId -match 'VID_05C6|VID_18D1' } | Select-Object Status,Class,FriendlyName,InstanceId | Format-Table -AutoSize" 2>/dev/null | head -60 || true

echo "=== DONE ==="
