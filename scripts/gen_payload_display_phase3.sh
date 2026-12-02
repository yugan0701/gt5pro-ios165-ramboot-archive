#!/bin/bash
# Phase 3 payload: display.final baseline + ca_vbl=1.
# ca_vbl=1 makes CoreAnimation take the display driver's VBL notifications
# (inject.c sets CA_FORCE_TIMER=1 for backboardd) instead of its own 60Hz
# CADisplayTimer -- the real 60Hz lock. fb_hz stays 144 (driver beat/VBL rate).
# Kernel/rootfs/boot unchanged from the delivered 2.8 baseline.
set -euo pipefail
ROOT=/root/gt5pro-build/refs/HackiOS-Ace5
K=$ROOT/out/giulia-kernel/mach.ace5-public
RAMDISK=/mnt/c/gt5boot/root.apfs.settings.v2
OUT=/mnt/c/gt5boot/run-payload.display.phase3.bin
EPOCH=$(date +%s)
# Identical to display.final cmdline except the single added token ca_vbl=1.
CMD="cpus=8 bootcpu=1 loader_return_after=180 epoch=$EPOCH sb_delay=8 touchscreen=0 buttons=1 cpufreq=2 cpufreq_ms=50 ddr=0 ace5_gpu_probe=20 ace5_gpu_direct=1 ace5_gpu_keep=1 ace5_gpu_pause=1 gl=1 wifi=0 adsp=0 battery=1 giulia_bl=1 fb_hz=144 fb_beat=1 ca_vbl=1 ace5_wifi=1 ace5_bt=1 ace5_wifi_join=1 ace5_touch=1 ace5_wifi_ssid=YOUR_WIFI_SSID ace5_wifi_pass=YOUR_WIFI_PASSWORD"
python3 "$ROOT/xnuloader/mkpayload.py" -o "$OUT" "kernel=$K" "ramdisk=$RAMDISK" --cmdline "$CMD"
sha256sum "$OUT"
echo DISPLAY_PHASE3_PAYLOAD_OK
