#!/bin/bash
# fb_clear diagnostic: delivery baseline (ca_vbl=1 + fb_gpu=1, statefix eagl lib in ramdisk)
# plus fb_clear=3 to clear the whole panel before each composited frame.
# Kernel was rebuilt with the fb_clear tunable; rollback kernel: mach.ace5-public.bak.pre-fbclear.
set -euo pipefail
ROOT=/root/gt5pro-build/refs/HackiOS-Ace5
K=$ROOT/out/giulia-kernel/mach.ace5-public
RAMDISK=/mnt/c/gt5boot/root.apfs.statefix
OUT=/mnt/c/gt5boot/run-payload.display.blitclear.bin
# Fall back to the delivery ramdisk if the statefix one is unavailable.
[ -f "$RAMDISK" ] || RAMDISK=/mnt/c/gt5boot/root.apfs.settings.v2
[ -f "$K" ] || { echo "NO_KERNEL"; exit 1; }
EPOCH=$(date +%s)
CMD="cpus=8 bootcpu=1 loader_return_after=180 epoch=$EPOCH sb_delay=8 touchscreen=0 buttons=1 cpufreq=2 cpufreq_ms=50 ddr=0 ace5_gpu_probe=20 ace5_gpu_direct=1 ace5_gpu_keep=1 ace5_gpu_pause=1 gl=1 wifi=0 adsp=0 battery=1 giulia_bl=1 fb_hz=144 fb_beat=1 ca_vbl=1 fb_gpu=1 fb_clear=3 ace5_wifi=1 ace5_bt=1 ace5_wifi_join=1 ace5_touch=1 ace5_wifi_ssid=YOUR_WIFI_SSID ace5_wifi_pass=YOUR_WIFI_PASSWORD"
python3 "$ROOT/xnuloader/mkpayload.py" -o "$OUT" "kernel=$K" "ramdisk=$RAMDISK" --cmdline "$CMD"
sha256sum "$OUT"
python3 -c '
d=open("'"$OUT"'","rb").read(); s=d.find(b"cpus=8"); e=d.find(b"\0",s)
print("CMDLINE", d[s:e].decode())
'
echo FBCLEAR_PAYLOAD_OK
