#!/bin/bash
# Final payload: 8 cores + SM8650 dynamic CPU frequency (no locked clocks).
set -uo pipefail
ROOT=/root/gt5pro-build/refs/HackiOS-Ace5
K=$ROOT/out/giulia-kernel/mach.ace5-public
RAMDISK=/mnt/c/gt5boot/root.apfs
OUT=/mnt/c/gt5boot/run-payload.bin
EPOCH=$(date +%s)
CMD="cpus=8 loader_return_after=120 epoch=$EPOCH sb_delay=8 touchscreen=0 buttons=0 cpufreq=2 cpufreq_ms=50 ddr=0 gpu=0 wifi=0 adsp=0 gl=1 ace5_wifi=1 ace5_bt=1 ace5_wifi_join=1 ace5_touch=1 ace5_wifi_ssid=YOUR_WIFI_SSID ace5_wifi_pass=YOUR_WIFI_PASSWORD"
echo "=== inputs ==="
ls -l "$K" "$RAMDISK"
echo "CMD=$CMD"
[ -f "$K" ] || { echo "ERROR: kernel missing"; exit 1; }
[ -f "$RAMDISK" ] || { echo "ERROR: ramdisk missing"; exit 1; }
cp -a "$OUT" "$OUT.bak.predynfinal.$EPOCH" 2>/dev/null || true
python3 "$ROOT/xnuloader/mkpayload.py" -o "$OUT" "kernel=$K" "ramdisk=$RAMDISK" --cmdline "$CMD"
rc=$?
echo "MKPAYLOAD_RC=$rc"
if [ $rc -ne 0 ]; then exit $rc; fi
echo "=== payload ==="
ls -l "$OUT"
sha256sum "$OUT"
echo "=== embedded boot-args ==="
strings "$OUT" | grep -oE 'cpus=[0-9]+ cpufreq=[0-9]+|cpufreq_ms=[0-9]+|ddr=[0-9]|ace5_wifi_(ssid|pass|join)=[^ ]*' | head
echo "PAYLOAD_DONE"
