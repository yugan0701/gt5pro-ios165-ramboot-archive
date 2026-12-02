#!/bin/bash
for f in /mnt/c/gt5boot/GT5Pro-IMG/audio-vendor/libs/_vendor_lib64_libar-*.so; do
  echo "=== $(basename "$f") ==="
  strings -a "$f" | grep -iE 'wsa|swr|soundwire|i2s|module|graph|sink|source|spf|dac|speaker' | sort -u | head -200
done
