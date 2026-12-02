#!/bin/bash
# GT5BT_D266: force BlueTool down the platform override-script path.
#
# Disassembly of /usr/sbin/BlueTool (iOS 16.5, ARM64):
#   0x100016474  orr  w8, w25, w26   ; w8 = isVendorInstall | isInternalInstall
#   0x100016478  cmp  w8, #1
#   0x10001647c  b.ne 0x100016738    ; skip override script lookup if not 1
#   0x100016480  ...  "we are going to look for override script in %s"
#                     stat("/etc/bluetool/<ProductHash>.boot.script")
#
# On this RAM volume MGCopyAnswer("ReleaseType") never returns Vendor, so
# w25=w26=0 and the existing /etc/bluetool/fd079b....boot.script is never
# consulted. Patch the single instruction to mov w8,#1 so the override
# script is used. This is the runtime equivalent of meizu21's ReleaseType.
set -euo pipefail
ROOT=/root/gt5pro-build/refs/HackiOS-Ace5
L=$ROOT/local/root-daily
SRC="$ROOT/ios165/rootfs/usr/sbin/BlueTool"
DST="$L/usr/sbin/BlueTool"
TS=$(date +%s)

echo "=== backup current BlueTool ==="
cp -a "$DST" "$DST.bak.vendor.$TS"

echo "=== patch ==="
python3 - "$DST" <<'PY'
import sys
p = sys.argv[1]
b = bytearray(open(p, 'rb').read())
off = 0x16474  # VMA 0x100016474, TEXT fileoff == vmaddr base 0x100000000
old_orr = bytes.fromhex('28 03 1a 2a')  # orr w8, w25, w26 (original)
old_zero = bytes.fromhex('08 00 80 52')  # mov w8, #0 (an earlier bad attempt)
new = bytes.fromhex('28 00 80 52')  # mov w8, #1
cur = b[off:off+4]
assert cur in (old_orr, old_zero, new), f'unexpected bytes at {hex(off)}: {cur.hex()}'
b[off:off+4] = new
open(p, 'wb').write(b)
print(f'patched {p} at {hex(off)}: {cur.hex()} -> {new.hex()}')
PY

echo "=== verify disassembly ==="
llvm-objdump-18 --macho -d --start-address=0x10001646c --stop-address=0x100016484 "$DST" 2>/dev/null | grep -A8 '100016474' || true

echo "=== re-sign ad-hoc (if ldid available) ==="
LDID=$(command -v ldid || true)
if [ -n "$LDID" ]; then
  "$LDID" -S "$DST" && echo "re-signed with ldid"
else
  echo "ldid not found; leaving signature as-is (RAM boot does not enforce it)"
fi
ls -l "$DST"
sha256sum "$DST"
echo "BLUETOOL_VENDOR_PATCH_OK"
