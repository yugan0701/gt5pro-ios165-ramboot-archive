#!/bin/bash
# Stream-extract each dyld cache sub-file from system.apfs and grep the PPM log strings.
A=/mnt/c/gt5boot/system.apfs
BASE=System/Cryptexes/OS/System/Library/Caches/com.apple.dyld/dyld_shared_cache_arm64
for n in 00 01 02 03 04 05 06 07 08 09 10 11 12 13 14 15 16 17 18 19 20 21 22 23 24 25 26 27 28 29 30 31 32 33 34 35; do
  hit=$(7z x -so "$A" "$BASE.$n" 2>/dev/null | strings -a | grep -iE 'PPM Error|No matching driver found' | head -5)
  if [ -n "$hit" ]; then echo "=== sub $n ==="; echo "$hit"; fi
done
echo SEARCH_DONE
