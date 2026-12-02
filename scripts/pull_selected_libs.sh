#!/bin/bash
ADB=/usr/local/bin/adb
OUT=C:/gt5boot/GT5Pro-IMG/audio-vendor/libs
mkdir -p "$OUT"
for p in \
  /vendor/lib64/libar-gpr.so \
  /vendor/lib64/libGPreqcancel.so \
  /vendor/lib64/libGPreqcancel_svc.so \
  /vendor/lib64/libnspframework.so \
  /vendor/lib64/libnspframeworkcore.so \
  /vendor/lib64/hw/audio.primary.pineapple.so \
  /vendor/lib64/hw/audio.primary.default.so; do
  n=$(echo "$p" | tr '/' '_')
  $ADB pull "$p" "$OUT/$n" >/dev/null 2>&1 && echo "OK $n" || echo "MISS $p"
done
ls -lh "$OUT"
