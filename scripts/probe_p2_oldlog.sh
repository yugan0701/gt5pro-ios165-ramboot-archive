#!/bin/bash
for f in /mnt/c/gt5boot/final-join.gpr.log /mnt/c/gt5boot/final-join.gprgraph.log; do
  echo "=== $f ==="
  stat -c '%n %s bytes' "$f"
  grep -a -n 'gpr\|GPR\|GRAPH\|graph\|900e\|EDL' "$f" | head -60
done
