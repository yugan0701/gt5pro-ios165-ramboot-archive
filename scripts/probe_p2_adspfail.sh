#!/bin/bash
L=/mnt/c/gt5boot/final-join.p2.log
echo "=== ADSP failure ==="
grep -a -i 'given up\|fatal\|crash\|failure\|dsp down\|shut it down\|stopped' "$L" | tail -80
echo "=== battmgr lines ==="
grep -a 'battmgr' "$L" | tail -40
