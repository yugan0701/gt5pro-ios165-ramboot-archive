#!/bin/bash
# Diagnostic payload: delivery baseline + glwait=1 + vblur=0.
# glwait=1: wait for the GPU at the end of every frame (glFinish) instead of relying
#           solely on the display driver's submission wait.
# vblur=0:  disable the variable-radius blur chain, to test whether blur color blocks
#           come from that multi-level path (as opposed to shared IOSurface memory).
# Neither changes surface sharing: blit_targets=1 / share_surfaces=1 stay on, so no
# full CPU copy (unlike glcopy=1).
set -euo pipefail
ROOT=/root/gt5pro-build/refs/HackiOS-Ace5
K=$ROOT/out/giulia-kernel/mach.ace5-public
RAMDISK=/mnt/c/gt5boot/root.apfs.settings.v2
OUT=/mnt/c/gt5boot/run-payload.display.glwait_vblur.bin
EPOCH=$(date +%s)
CMD="cpus=8 bootcpu=1 loader_return_after=180 epoch=$EPOCH sb_delay=8 touchscreen=0 buttons=1 cpufreq=2 cpufreq_ms=50 ddr=0 ace5_gpu_probe=20 ace5_gpu_direct=1 ace5_gpu_keep=1 ace5_gpu_pause=1 gl=1 wifi=0 adsp=0 battery=1 giulia_bl=1 fb_hz=144 fb_beat=1 ca_vbl=1 fb_gpu=1 glwait=1 vblur=0 ace5_wifi=1 ace5_bt=1 ace5_wifi_join=1 ace5_touch=1 ace5_wifi_ssid=YOUR_WIFI_SSID ace5_wifi_pass=YOUR_WIFI_PASSWORD"
python3 "$ROOT/xnuloader/mkpayload.py" -o "$OUT" "kernel=$K" "ramdisk=$RAMDISK" --cmdline "$CMD"
sha256sum "$OUT"
echo DISPLAY_GLWAIT_VBLUR_PAYLOAD_OK
