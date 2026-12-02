#!/bin/bash
# Battmgr/ADSP-recovery candidate payload.
# Based on display.final baseline; changes:
#   - kernel: mach.ace5-battmgr (IPCC 0x408000 -> 0x406000)
#   - cmdline: remove battery=1 (mutually exclusive with battmgr), add adsp=1 battmgr=2
# Root/settings.v2 unchanged. This is a CANDIDATE; delivery baseline stays untouched.
set -euo pipefail
ROOT=/root/gt5pro-build/refs/HackiOS-Ace5
K=$ROOT/out/giulia-kernel/mach.ace5-battmgr
RAMDISK=/mnt/c/gt5boot/root.apfs.settings.v2   # firmware lives in system.apfs.a2d /fw (read via disk 1)
OUT=/mnt/c/gt5boot/run-payload.battmgr.bin
EPOCH=$(date +%s)
# adsp=1 battmgr=2: bring up the audio DSP and dump every battery property once to the log.
# Final path: bring up the DSP and use battmgr's live PMIC_RTR_ADSP_APPS battery data.
# battery=1 is removed because battmgr_start() explicitly refuses to run with it.
# battmgr=2 additionally dumps every battery/USB property once before the live loop.
CMD="cpus=8 bootcpu=1 loader_return_after=180 epoch=$EPOCH sb_delay=8 touchscreen=0 buttons=1 cpufreq=2 cpufreq_ms=50 ddr=0 ace5_gpu_probe=20 ace5_gpu_direct=1 ace5_gpu_keep=1 ace5_gpu_pause=1 gl=1 wifi=0 adsp=1 battmgr=2 giulia_bl=1 fb_hz=144 fb_beat=1 ca_vbl=1 fb_gpu=1 ace5_wifi=1 ace5_bt=1 ace5_wifi_join=1 ace5_touch=1 ace5_wifi_ssid=YOUR_WIFI_SSID ace5_wifi_pass=YOUR_WIFI_PASSWORD"
python3 "$ROOT/xnuloader/mkpayload.py" -o "$OUT" "kernel=$K" "ramdisk=$RAMDISK" --cmdline "$CMD"
sha256sum "$OUT"
echo BATTMGR_PAYLOAD_OK
