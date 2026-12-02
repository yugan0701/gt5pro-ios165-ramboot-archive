#!/bin/bash
# Rebuild xnuloader (with giulia charger gate fix) and boot.img, backup original first.
set -euo pipefail
mkdir -p /tmp/llvmbin
ln -sf /usr/bin/llvm-objcopy-18 /tmp/llvmbin/llvm-objcopy
export PATH=/tmp/llvmbin:$PATH
ROOT=/root/gt5pro-build/refs/HackiOS-Ace5
MU=/root/Mu-Silicium
DTB=/root/gt5pro-build/device-collect/device-clean.dtb
BOOT=/mnt/c/gt5boot/boot.img
TS=$(date +%s)
cp -a "$BOOT" "$BOOT.bak.battery.$TS"
echo "backed up boot.img -> $BOOT.bak.battery.$TS"

echo "=== rebuild loader (kernel stage) ==="
CC=clang-18 LLD_LINK=lld-link-18 bash "$ROOT/tools/ace5/build-loader.sh" kernel
sha256sum "$ROOT/out/giulia-kernel/loader.efi" "$ROOT/out/giulia-kernel/usb-payload.bin"

echo "=== repack boot.img ==="
python3 "$ROOT/tools/ace5/pack-boot.py" --mu "$MU" --dtb "$DTB" \
  --output "$BOOT" --stage kernel
cp "$BOOT.json" /mnt/c/gt5boot/boot.battery.json 2>/dev/null || true
sha256sum "$BOOT"
ls -lh "$BOOT"
echo REBUILD_BOOT_BATTERY_OK
