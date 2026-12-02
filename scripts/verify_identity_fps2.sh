#!/bin/bash
# Strict framerate comparison from original logs: "NNN frames in XXXX ms (NNN a second)"
D=/mnt/c/gt5boot
for f in final-join.display.b.hz120.log final-join.identity.iphone143.log \
         final-join.display.phase3.log final-join.display.final.gpu.log \
         final-join.delivery.iphone143.log final-join.p1.log; do
  P="$D/$f"
  echo "========== $f =========="
  [ -s "$P" ] || { echo MISSING; continue; }
  printf 'ID  : '; grep -aoE 'iPhone14,3|iPhone10,3|d64ap|d22ap' "$P" | sort -u | tr '\n' ' '; echo
  printf 'ca_vbl=%s  fb_gpu=%s\n' "$(grep -ac 'ca_vbl=1' "$P")" "$(grep -ac 'GPU display layers=' "$P")"
  grep -aoE '\([0-9]+ a second\)' "$P" | grep -aoE '[0-9]+' | sort -n | awk '
    {a[NR]=$1; s+=$1; if($1>=60) hi++; if($1>=100) vhi++}
    END {if(NR==0){print "  no samples"; exit}
         med=(NR%2)?a[(NR+1)/2]:(a[NR/2]+a[NR/2+1])/2;
         printf "  windows=%d  min=%d  median=%.0f  max=%d  >=60:%d  >=100:%d  avg=%.0f\n",
                NR,a[1],med,a[NR],hi,vhi,s/NR}'
done
