#!/bin/bash
set -e
mkdir -p /tmp/ppm && cd /tmp/ppm
BASE=System/Cryptexes/OS/System/Library/Caches/com.apple.dyld/dyld_shared_cache_arm64
7z x -y /mnt/c/gt5boot/system.apfs "$BASE.31" >/dev/null 2>&1
F=$(find /tmp/ppm -name 'dyld_shared_cache_arm64.31' | head -1)
echo "=== PPM ApplePPM 相关的 client / method 字符串（db3000-db3c00） ==="
strings -a -t x "$F" | awk '{o=strtonum("0x"$1); if (o>=strtonum("0xdb3000") && o<=strtonum("0xdb3d00")) print}' 2>/dev/null | head -100
echo "=== 兜底：grep ApplePPM 周边 ==="
strings -a -t x "$F" | grep -iE 'ApplePPM|PPMUserClient|PPMClient|ppm.*client|externalMethod' | head -40
echo DONE
