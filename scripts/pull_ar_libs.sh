#!/bin/bash
set -uo pipefail
ADB=/usr/local/bin/adb
OUT=/mnt/c/gt5boot/GT5Pro-IMG/audio-vendor/libs
mkdir -p "$OUT"
for p in /vendor/lib64/libar-acdb.so /vendor/lib64/libar-gsl.so /vendor/lib64/libar-pal.so; do
  n=$(echo "$p" | tr '/' '_')
  if $ADB shell "cat $p" > "$OUT/$n" 2>/dev/null; then
    sz=$(stat -c %s "$OUT/$n" 2>/dev/null || echo 0)
    echo "OK $n $sz"
  else
    echo "MISS $p"
  fi
done
