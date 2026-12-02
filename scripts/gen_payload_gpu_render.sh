#!/bin/bash
# Validated A750 rendering config: stage20 + gpu-direct + gpu-keep (Mesa FD750).
# gpu=0 (default, do NOT set gpu=1); bootcpu=1; finite return timer.
# Keeps cpus=8 + cpufreq=2 dynamic DVFS and the Xiaomi WiFi credentials.
set -uo pipefail
ROOT=/root/gt5pro-build/refs/HackiOS-Ace5
K=$ROOT/out/giulia-kernel/mach.ace5-public
RAMDISK=/mnt/c/gt5boot/root.apfs
OUT=/mnt/c/gt5boot/run-payload.bin
EPOCH=$(date +%s)
CMD="cpus=8 bootcpu=1 loader_return_after=180 epoch=$EPOCH sb_delay=8 touchscreen=0 buttons=0 cpufreq=2 cpufreq_ms=50 ddr=0 ace5_gpu_probe=20 ace5_gpu_direct=1 ace5_gpu_keep=1 ace5_gpu_pause=1 gl=1 wifi=0 adsp=0 ace5_wifi=1 ace5_bt=1 ace5_wifi_join=1 ace5_touch=1 ace5_wifi_ssid=YOUR_WIFI_SSID ace5_wifi_pass=YOUR_WIFI_PASSWORD"
echo "=== inputs ==="
ls -l "$K" "$RAMDISK"
sha256sum "$K" "$RAMDISK"
echo "CMD=$CMD"
[ -f "$K" ] || { echo "ERROR: kernel missing"; exit 1; }
[ -f "$RAMDISK" ] || { echo "ERROR: ramdisk missing"; exit 1; }
cp -a "$OUT" "$OUT.bak.gpurender.$EPOCH" 2>/dev/null || true
python3 "$ROOT/xnuloader/mkpayload.py" -o "$OUT" "kernel=$K" "ramdisk=$RAMDISK" --cmdline "$CMD"
rc=$?
echo "MKPAYLOAD_RC=$rc"
if [ $rc -ne 0 ]; then exit $rc; fi
echo "=== payload ==="
ls -l "$OUT"
sha256sum "$OUT"
echo "=== embedded boot-args ==="
strings "$OUT" | grep -oE 'ace5_gpu_[a-z]+=[0-9]+|cpus=[0-9]+|cpufreq=[0-9]+' | head
echo "PAYLOAD_DONE"
