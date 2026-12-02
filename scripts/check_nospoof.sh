#!/bin/bash
# Verify the post-spoof-removal delivery run.
L=/mnt/c/gt5boot/final-join.delivery.nospoof.log
R=/mnt/c/gt5boot/final-run.delivery.nospoof.log
echo "=== files ==="
ls -l "$L" "$R"
echo "=== identity ==="
grep -aoE 'iPhone14,3|iPhone10,3|d64ap|d22ap' "$L" | sort | uniq -c | tr '\n' ' '; echo
echo "=== boot-arg effects ==="
printf 'ca_vbl=%s  fb_gpu=%s  adsp=%s battmgr=%s\n' \
  "$(grep -ac 'ca_vbl=1' "$L")" \
  "$(grep -ac 'GPU display layers=' "$L")" \
  "$(grep -ac 'adsp=1' "$L")" \
  "$(grep -ac 'battmgr=2' "$L")"
echo "=== framerate ==="
grep -aoE '\([0-9]+ a second\)' "$L" | grep -aoE '[0-9]+' | sort -n | awk '
 {a[NR]=$1;s+=$1;if($1>=60)hi++;if($1>=100)vhi++}
 END{if(!NR){print "  no samples";exit}
 med=(NR%2)?a[(NR+1)/2]:(a[NR/2]+a[NR/2+1])/2;
 printf "  windows=%d min=%d median=%.0f max=%d >=60:%d >=100:%d avg=%.0f\n",NR,a[1],med,a[NR],hi,vhi,s/NR}'
echo "=== battery ==="
grep -aoE 'SOC=[-0-9]+%|b\.percent_hundredths=[0-9]+|property 3[01]=[0-9]+|ANDROID_GROUND_TRUTH level=[0-9]+' "$L" | tail -14 | tr '\n' ' '; echo
grep -aoE 'SOC=[-0-9]+%' "$L" | sort | uniq -c | sort -rn | head -6 | tr '\n' ' '; echo
echo "=== regressions ==="
for k in 'reason=130' 'NOT_CODESIGNED' 'timed out' 'stackDidStart' 'display_test COMPLETE failures=' 'failed to retrieve registry ID for display' 'AppliedPanelLevel='; do
  printf '  %-46s %s\n' "$k" "$(grep -ac "$k" "$L")"
done
echo "=== DSP / battmgr ==="
grep -a 'audio services UP\|DSP is up\|BATT.*up\|battmgr' "$L" | tail -6 | cut -c1-180
echo "=== log head/tail ==="
head -6 "$L" | cut -c1-160
echo '--- tail ---'
tail -8 "$L" | cut -c1-160
