#!/bin/bash
# Restore redwood_adsp.c to the verified A9 battmgr state (no GPR graph probe).
# The pre-a9 backup is A8-applied source; re-apply fix_a9_capacity_index.py on top.
set -uo pipefail
D=/root/gt5pro-build/refs/HackiOS-Ace5/xnu-src/xnu-8796.121.2/bsd/dev
S=$D/redwood_adsp.c
BAK=$D/redwood_adsp.c.pre-a9.1796187315
PY=/mnt/c/gt5boot/fix_a9_capacity_index.py

[ -f "$BAK" ] || { echo "ERROR: pre-a9 backup missing"; exit 1; }
[ -f "$PY" ] || { echo "ERROR: A9 patch script missing"; exit 1; }

cp "$S" "$D/redwood_adsp.c.bak.gprgraph.$(date +%s)"
cp "$BAK" "$S"
python3 "$PY" "$S"

echo "RESTORED SHA=$(sha256sum "$S" | cut -d' ' -f1)"
grep -n 'BATT_CAPACITY\|percent_hundredths' "$S" | head -6
if grep -q 'gpr_graph_open_probe\|GRAPH_OPEN I2S\|shm_phys' "$S"; then
  echo "ERROR: GPR graph probe still present"; exit 1
fi
echo "RESTORE_A9_OK"
