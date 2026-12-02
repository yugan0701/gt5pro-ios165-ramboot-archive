#!/bin/bash
set -euo pipefail
SRC=/root/gt5pro-build/refs/HackiOS-Ace5/xnu-src/xnu-8796.121.2/bsd/dev/redwood_adsp.c
BAK=$SRC.bak.pre-p2frag
if [ ! -f "$BAK" ]; then
  cp -f "$SRC" "$BAK"
fi
sha256sum "$SRC" "$BAK"
python3 /mnt/c/gt5boot/patch_p2_frag.py "$SRC"
sha256sum "$SRC"
grep -n 'p2_glink_send_frag\|GLINK .* fragments' "$SRC" | head -20
