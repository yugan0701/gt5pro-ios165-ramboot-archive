#!/bin/bash
set -euo pipefail
SDK=/root/theos/sdks/iPhoneOS16.5.sdk
LD=/root/theos/toolchain/linux/iphone/bin/ld
LDID=/root/theos/toolchain/linux/iphone/bin/ldid
SRC=/mnt/c/gt5boot/ppm_quiet.c
OUT=/root/gt5boot-work/libppmquiet.dylib
mkdir -p /root/gt5boot-work
cp "$SRC" /root/gt5boot-work/ppm_quiet.m
/usr/bin/clang -target arm64-apple-ios16.5 \
  -isysroot "$SDK" \
  -F "$SDK/System/Library/Frameworks" \
  -fobjc-arc -O2 -fPIC -shared \
  -fuse-ld="$LD" \
  -L "$SDK/usr/lib" -L "$SDK/System/Library/Frameworks" \
  -framework Foundation \
  -o "$OUT" /root/gt5boot-work/ppm_quiet.m
"$LDID" -S "$OUT"
echo "=== built ==="
ls -lh "$OUT"
sha256sum "$OUT"
file "$OUT"
echo PPM_QUIET_BUILD_OK
