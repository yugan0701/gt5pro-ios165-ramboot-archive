#!/bin/bash
set -e
SRC=/mnt/c/gt5boot/ace5_ath12k_board.c.new
DST=/root/gt5pro-build/refs/HackiOS-Ace5/xnu-src/xnu-8796.121.2/bsd/dev/ace5_ath12k_board.c
[ -f "$SRC" ] || { echo "ERROR: SRC missing: $SRC"; exit 1; }
[ -f "$DST" ] || { echo "ERROR: DST missing: $DST"; exit 1; }
grep -q "ace5_wifi_ssid" "$SRC" || { echo "ERROR: SRC not patched"; exit 1; }
cp -a "$DST" "$DST.bak.precred.$(date +%s)"
cp "$SRC" "$DST"
echo "--- synced DST ---"
grep -n "ace5_wifi_ssid\|ace5_wifi_pass\|Xiaomi 15 Pro" "$DST" | head
sha256sum "$DST"
echo "SYNC_OK"
