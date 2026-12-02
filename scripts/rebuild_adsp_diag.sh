#!/bin/bash
set -e
SRC=/root/gt5pro-build/refs/HackiOS-Ace5/xnu-src/xnu-8796.121.2/bsd/dev/redwood_adsp.c
echo "=== no-fw diag line ==="
grep -n 'no fw/' "$SRC" | head -2
cd /root/gt5pro-build/refs/HackiOS-Ace5
source xnu-env.sh
export PATH="$XNUDEPS/host/bin:$PATH"
touch "$SRC"
bash xnu-build.sh -j8 2>&1 | tail -3 || true
K=/root/gt5pro-build/refs/HackiOS-Ace5/xnu-src/xnu-8796.121.2/BUILD/obj/DEVELOPMENT_ARM64_BCM2837/mach.development.bcm2837.unstripped
ls -lh --time-style=+%H:%M:%S "$K"
sha256sum "$K"
