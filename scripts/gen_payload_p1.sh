#!/bin/bash
# P1 apps-SMMU takeover payload: P1 kernel + baseline settings root + battmgr/ADSP.
# Adds smmutakeover=1 to the delivery cmdline. Boundary: no graph, no DSP handoff.
set -euo pipefail
ROOT=/root/gt5pro-build/refs/HackiOS-Ace5
K=$ROOT/out/giulia-kernel/mach.ace5-p1smmu
RAMDISK=/mnt/c/gt5boot/root.apfs.settings.v2
OUT=/mnt/c/gt5boot/run-payload.p1smmu.bin
EPOCH=$(date +%s)
CMD="cpus=8 bootcpu=1 loader_return_after=180 epoch=$EPOCH sb_delay=8 touchscreen=0 buttons=1 cpufreq=2 cpufreq_ms=50 ddr=0 ace5_gpu_probe=20 ace5_gpu_direct=1 ace5_gpu_keep=1 ace5_gpu_pause=1 gl=1 wifi=0 adsp=1 battmgr=2 smmutakeover=1 giulia_bl=1 fb_hz=144 fb_beat=1 ca_vbl=1 fb_gpu=1 ace5_wifi=1 ace5_bt=1 ace5_wifi_join=1 ace5_touch=1 ace5_wifi_ssid=YOUR_WIFI_SSID ace5_wifi_pass=YOUR_WIFI_PASSWORD"
python3 "$ROOT/xnuloader/mkpayload.py" -o "$OUT" "kernel=$K" "ramdisk=$RAMDISK" --cmdline "$CMD"
sha256sum "$OUT"
echo P1_PAYLOAD_OK
