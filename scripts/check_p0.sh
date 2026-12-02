#!/bin/bash
L=/mnt/c/gt5boot/final-join.p0.log
echo "=== battery SOC ==="
grep -a 'SOC=' "$L" | tail -4
echo "=== DSP up ==="
grep -a 'THE AUDIO DSP IS UP' "$L" | tail -1
echo "=== battmgr capacity ==="
grep -a 'battmgr' "$L" | grep -a 'capacity' | tail -3
echo "=== regressions ==="
for p in 'reason=130' 'NOT_CODESIGNED' 'timed out'; do
  printf '%s = ' "$p"
  grep -ac "$p" "$L" || true
done
echo "=== identity ==="
grep -aoE 'iPhone14,3|d64ap' "$L" | sort | uniq -c | head
echo "=== smmu diag lines ==="
grep -ac 'smmudiag:' "$L" || true
echo "=== stackDidStart ==="
grep -ac 'stackDidStart' "$L" || true
