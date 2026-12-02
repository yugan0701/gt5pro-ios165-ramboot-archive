#!/bin/bash
set -uo pipefail
ADB=/usr/local/bin/adb
OUT=/mnt/c/gt5boot/GT5Pro-IMG/audio-vendor/libs
mkdir -p "$OUT"
for p in \
  /vendor/lib64/libar-gpr.so \
  /vendor/lib64/libGPreqcancel.so \
  /vendor/lib64/libGPreqcancel_svc.so \
  /vendor/lib64/libnspframework.so \
  /vendor/lib64/libnspframeworkcore.so \
  /vendor/lib64/libnspframeworkcoreutility.so \
  /vendor/lib64/hw/audio.primary.pineapple.so; do
  n=$(echo "$p" | tr '/' '_')
  if $ADB shell "cat $p" > "$OUT/$n" 2>/dev/null; then
    sz=$(stat -c %s "$OUT/$n" 2>/dev/null || echo 0)
    if [ "$sz" -gt 4096 ]; then echo "OK $n $sz"; else echo "BAD $n $sz"; rm -f "$OUT/$n"; fi
  else
    echo "MISS $p"
  fi
done
ls -lh "$OUT"
