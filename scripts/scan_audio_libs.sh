#!/bin/bash
for f in /mnt/c/gt5boot/GT5Pro-IMG/audio-vendor/libs/*.so; do
  echo "=== $(basename "$f") ==="
  strings -a "$f" | grep -iE 'wsa|swr|soundwire|i2s|sink|source|module_id|audioreach' | sort -u | head -100
done
