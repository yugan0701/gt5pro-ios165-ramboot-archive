#!/bin/bash
L=/mnt/c/gt5boot/final-join.p2.log
R=/mnt/c/gt5boot/final-run.p2.log
echo "=== files ==="
ls -l "$L" "$R" 2>/dev/null
echo "=== P2 graph steps ==="
grep -a "adsp: p2:" "$L" | head -80
echo "=== P1 takeover (must still pass) ==="
grep -a "smmutakeover" "$L" | head -40
echo "=== post-run state from run log ==="
grep -a "product=\|ADB_STATE\|FB_DEVICES\|result=" "$R" | tail -15
echo "=== battery ==="
grep -a "SOC=" "$L" | tail -4
echo "=== DSP up ==="
grep -a "THE AUDIO DSP IS UP" "$L" | tail -1
echo "=== identity ==="
grep -aoE "iPhone14,3|d64ap" "$L" | sort | uniq -c | head
echo "=== regressions ==="
for p in "reason=130" "NOT_CODESIGNED" "timed out" "stackDidStart"; do
  echo -n "$p = "; grep -ac "$p" "$L" || true
done
echo "=== fps windows ==="
grep -aoE "[0-9]+ a second" "$L" | sort -n | tail -6
echo "=== DONE ==="
