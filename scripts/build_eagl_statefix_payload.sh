#!/bin/bash
# Rebuild libredwood-gl.dylib with the three ported K90 eagl state-machine fixes
# (SM-09 clear write-mask + group clear-before-read, SM-11 vblur chain invalidation),
# repack the settings.v2 ramdisk, and generate a candidate payload on top of the
# delivered cmdline (ca_vbl=1 + fb_gpu=1). Does NOT touch the delivered payload.
set -euo pipefail
ROOT=/root/gt5pro-build/refs/HackiOS-Ace5
L=$ROOT/local
SRC=$L/root-daily.settings
OUTROOT=/mnt/c/gt5boot
RAMDISK=$OUTROOT/root.apfs.statefix
PAY=$OUTROOT/run-payload.display.statefix.bin
BUILD=$ROOT/out/statefix-userland
TS=$(date +%s)

echo "=== 0. backup current delivered lib and ramdisk ==="
[ -f "$SRC/lib/libredwood-gl.dylib" ] || { echo "missing lib"; exit 1; }
cp -a "$SRC/lib/libredwood-gl.dylib" "$SRC/lib/libredwood-gl.dylib.bak.pre-statefix"
cp -a "$OUTROOT/root.apfs.settings.v2" "$OUTROOT/root.apfs.settings.v2.bak.pre-statefix"
sha256sum "$SRC/lib/libredwood-gl.dylib.bak.pre-statefix" "$OUTROOT/root.apfs.settings.v2.bak.pre-statefix"

echo "=== 1. rebuild GPU userland with patched eagl.c ==="
rm -rf "$BUILD"
mkdir -p "$BUILD"
cd "$ROOT"
THEOS=/root/theos bash tools/ace5/build-gpu-userland.sh "$BUILD" 2>&1 | tail -20

echo "=== 2. install rebuilt libredwood-gl.dylib into settings root ==="
sha256sum "$BUILD/libredwood-gl.dylib"
cp -a "$BUILD/libredwood-gl.dylib" "$SRC/lib/libredwood-gl.dylib"
chmod 644 "$SRC/lib/libredwood-gl.dylib"
sha256sum "$SRC/lib/libredwood-gl.dylib"

echo "=== 3. repack APFS ramdisk (statefix) ==="
cd "$L"
python3 ../tools/apfs/mkapfs.py -z --plain fw -o root-daily.statefix.apfs redwood=root-daily.settings 2>&1 | tail -8
sha256sum root-daily.statefix.apfs
cp root-daily.statefix.apfs "$RAMDISK"
sha256sum "$RAMDISK"

echo "=== 4. generate candidate payload (delivered cmdline) ==="
K=$ROOT/out/giulia-kernel/mach.ace5-public
EPOCH=$(date +%s)
CMD="cpus=8 bootcpu=1 loader_return_after=180 epoch=$EPOCH sb_delay=8 touchscreen=0 buttons=1 cpufreq=2 cpufreq_ms=50 ddr=0 ace5_gpu_probe=20 ace5_gpu_direct=1 ace5_gpu_keep=1 ace5_gpu_pause=1 gl=1 wifi=0 adsp=0 battery=1 giulia_bl=1 fb_hz=144 fb_beat=1 ca_vbl=1 fb_gpu=1 ace5_wifi=1 ace5_bt=1 ace5_wifi_join=1 ace5_touch=1 ace5_wifi_ssid=YOUR_WIFI_SSID ace5_wifi_pass=YOUR_WIFI_PASSWORD"
python3 "$ROOT/xnuloader/mkpayload.py" -o "$PAY" "kernel=$K" "ramdisk=$RAMDISK" --cmdline "$CMD"
sha256sum "$PAY"
python3 -c '
d=open("'$PAY'","rb").read(); s=d.find(b"cpus=8"); e=d.find(b"\0",s)
print("CMDLINE", d[s:e].decode())
'
echo "EAGL_STATEFIX_PAYLOAD_OK"
