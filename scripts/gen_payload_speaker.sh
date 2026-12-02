#!/bin/bash
# Speaker-fix validation payload: A9 battmgr/ADSP kernel + the settings.v2 root
# with mediaserverd/nanoregistryd restored. Same cmdline as the delivery battmgr
# payload so the only variable is the audio consumer chain in the root.
set -euo pipefail
ROOT=/root/gt5pro-build/refs/HackiOS-Ace5
K=$ROOT/out/giulia-kernel/mach.ace5-battmgr
RAMDISK=/mnt/c/gt5boot/root.apfs.speaker.v1
OUT=/mnt/c/gt5boot/run-payload.battmgr.speaker.bin
EPOCH=$(date +%s)
CMD="cpus=8 bootcpu=1 loader_return_after=180 epoch=$EPOCH sb_delay=8 touchscreen=0 buttons=1 cpufreq=2 cpufreq_ms=50 ddr=0 ace5_gpu_probe=20 ace5_gpu_direct=1 ace5_gpu_keep=1 ace5_gpu_pause=1 gl=1 wifi=0 adsp=1 battmgr=2 giulia_bl=1 fb_hz=144 fb_beat=1 ca_vbl=1 fb_gpu=1 ace5_wifi=1 ace5_bt=1 ace5_wifi_join=1 ace5_touch=1 ace5_wifi_ssid=YOUR_WIFI_SSID ace5_wifi_pass=YOUR_WIFI_PASSWORD"
python3 "$ROOT/xnuloader/mkpayload.py" -o "$OUT" "kernel=$K" "ramdisk=$RAMDISK" --cmdline "$CMD"
sha256sum "$OUT"
echo SPEAKER_PAYLOAD_OK
