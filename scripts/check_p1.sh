#!/bin/bash
L=/mnt/c/gt5boot/final-join.p1.log
R=/mnt/c/gt5boot/final-run.p1.log
echo "=== files ==="
ls -l "$L" "$R" 2>/dev/null
echo "=== smmutakeover probe ==="
grep -a "smmutakeover" "$L" | head -40
echo "=== smmudiag (P0, should be absent: boot-arg off) ==="
grep -ac "smmudiag" "$L" || true
echo "=== post-run state from run log ==="
grep -a "ADB_STATE\|FB_DEVICES\|result=" "$R" | tail -10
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
