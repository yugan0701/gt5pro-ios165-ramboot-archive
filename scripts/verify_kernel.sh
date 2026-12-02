#!/bin/bash
K=/root/gt5pro-build/refs/HackiOS-Ace5/out/giulia-kernel/mach.ace5-public
echo "=== kernel file ==="
ls -l "$K"
sha256sum "$K"
echo "=== boot-arg strings in kernel ==="
if strings "$K" | grep -q 'ace5_wifi_ssid'; then echo "FOUND ace5_wifi_ssid"; else echo "MISSING ace5_wifi_ssid"; fi
if strings "$K" | grep -q 'ace5_wifi_pass'; then echo "FOUND ace5_wifi_pass"; else echo "MISSING ace5_wifi_pass"; fi
echo "=== context ==="
strings "$K" | grep -E 'ace5_wifi_ssid|ace5_wifi_pass|ace5_wifi_join' | head
echo "=== old hardcoded still present? ==="
strings "$K" | grep -q 'Xiaomi 15 Pro' && echo "WARN: old ssid string still in binary (fallback)" || echo "no old ssid string"
