#!/bin/bash
# Rebuild xnuloader with iPhone14,3 identity spoof and repack boot.img.
# Uses the same toolchain aliases as the battery rebuild (llvm-objcopy -> -18).
set -euo pipefail
mkdir -p /tmp/llvmbin
ln -sf /usr/bin/llvm-objcopy-18 /tmp/llvmbin/llvm-objcopy
export PATH=/tmp/llvmbin:$PATH
ROOT=/root/gt5pro-build/refs/HackiOS-Ace5
MU=/root/Mu-Silicium
DTB=/root/gt5pro-build/device-collect/device-clean.dtb
BOOT=/mnt/c/gt5boot/boot.img

echo "=== rebuild loader (kernel stage, with iPhone14,3 identity) ==="
CC=clang-18 LLD_LINK=lld-link-18 bash "$ROOT/tools/ace5/build-loader.sh" kernel
sha256sum "$ROOT/out/giulia-kernel/loader.efi" "$ROOT/out/giulia-kernel/usb-payload.bin"

echo "=== confirm identity strings inside loader.efi ==="
strings "$ROOT/out/giulia-kernel/loader.efi" | grep -E 'iPhone14,3|D64AP' | head -5 || true

echo "=== repack boot.img ==="
python3 "$ROOT/tools/ace5/pack-boot.py" --mu "$MU" --dtb "$DTB" \
  --output "$BOOT" --stage kernel
sha256sum "$BOOT"
ls -lh "$BOOT"
echo REBUILD_BOOT_IDENTITY_OK
