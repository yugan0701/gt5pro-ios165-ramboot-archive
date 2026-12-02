#!/bin/bash
echo "=== Meizu21Gpr.inc graph commands ==="
grep -n '0100100[0-9A-F]\|0100101[0-9A-F]\|PREPARE\|GRAPH_START\|GRAPH_STOP' /root/gt5pro-build/refs/UniXNU-meizu21/kernel/overlay/iokit/Kernel/meizu21-ufs-root/battery/Meizu21Gpr.inc | head -100
echo "=== MeizuAmp.inc graph commands ==="
grep -n '0100100[0-9A-F]\|PREPARE\|GRAPH_START\|GRAPH_STOP\|apmSimple\|graphOpen' /root/gt5pro-build/refs/UniXNU-meizu21/kernel/overlay/iokit/Kernel/meizu21-ufs-root/MeizuAmp.inc | head -100
echo "=== earlier gprgraph log statuses ==="
grep -a 'adsp: gpr:' /mnt/c/gt5boot/final-join.gprgraph.log | tail -60
