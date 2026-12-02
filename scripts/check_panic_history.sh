#!/bin/bash
for f in /mnt/c/gt5boot/final-join.*.log; do
  n=$(grep -ac 'Console I/O from interrupt-disabled context' "$f" 2>/dev/null)
  case "$n" in ''|0) ;; *) echo "$n  $(basename "$f")" ;; esac
done
echo '=== probe-ended lines in past logs ==='
for f in /mnt/c/gt5boot/final-join.display.final.gpu.log /mnt/c/gt5boot/final-join.delivery.iphone143.log /mnt/c/gt5boot/final-join.p1.log; do
  echo "-- $(basename $f)"
  grep -ac 'probe ended; CX off' "$f"
done
