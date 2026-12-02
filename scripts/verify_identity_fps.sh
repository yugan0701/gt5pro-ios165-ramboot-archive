#!/bin/bash
# Verify whether iPhone14,3 identity spoof actually affects framerate.
# Compare original logs only. No device action.
D=/mnt/c/gt5boot
for f in final-join.display.b.hz120.log final-join.identity.iphone143.log \
         final-join.display.phase3.log final-join.display.final.gpu.log \
         final-join.delivery.iphone143.log final-join.p1.log; do
  P="$D/$f"
  echo "========== $f =========="
  if [ ! -s "$P" ]; then echo "MISSING/EMPTY"; continue; fi
  printf 'identity: '
  grep -aoE 'iPhone14,3|iPhone10,3|d64ap|d22ap|D64AP|D22AP' "$P" | sort | uniq -c | tr '\n' ' '
  echo
  printf 'ca_vbl : '
  grep -ac 'ca_vbl=1' "$P"
  printf 'fb_gpu : '
  grep -ac 'GPU display layers=' "$P"
  echo '-- fps samples --'
  grep -aoE '[0-9]+(\.[0-9]+)? ?fps' "$P" | tr 'A-Z' 'a-z' | sort -nr -k1,1 | head -12 | tr '\n' ' '
  echo
  echo '-- refresh statistics --'
  grep -aoE 'under 10 ms|[0-9]+ in 100 under [0-9]+ ms|for the next refresh' "$P" | sort | uniq -c | head -12 | tr '\n' ' '
  echo
done
