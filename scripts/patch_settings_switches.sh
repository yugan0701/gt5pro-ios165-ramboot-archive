#!/bin/bash
# Enable iOS Settings switches for WiFi/Bluetooth without touching the validated
# final payload. Produces root.apfs.settings from a copied root-daily source.
set -euo pipefail

L=/root/gt5pro-build/refs/HackiOS-Ace5/local
SRC=$L/root-daily.settings
BTWORK=/root/gt5boot-work/btbin
BLUETOOTH_SOURCE=$BTWORK/usr/sbin/bluetoothd
OUT=/mnt/c/gt5boot/root.apfs.settings

echo "=== source tree ==="
ls -ld "$SRC"

echo "=== extract original bluetoothd from system.apfs ==="
mkdir -p "$BTWORK"
7z x -y /mnt/c/gt5boot/system.apfs usr/sbin/bluetoothd -o"$BTWORK" >/dev/null
ls -l "$BLUETOOTH_SOURCE"

echo "=== patch bluetoothd power-state getters ==="
python3 - "$BLUETOOTH_SOURCE" "$SRC/usr/sbin/bluetoothd" <<'PY'
import sys
src, dst = sys.argv[1], sys.argv[2]
b = bytearray(open(src, 'rb').read())
# VMA 0x1003a5ee8 -> file 0x3a5ee8: ldr w8, [x19,#0x70] -> mov w8,#1
# VMA 0x1003a5f1c -> file 0x3a5f1c: ldr w0, [x19,#0x70] -> mov w0,#1
patches = [
    (0x3a5ee8, bytes.fromhex('68 72 40 b9'), bytes.fromhex('28 00 80 52')),
    (0x3a5f1c, bytes.fromhex('60 72 40 b9'), bytes.fromhex('20 00 80 52')),
]
for off, old, new in patches:
    got = bytes(b[off:off+4])
    if got != old:
        raise SystemExit('bad bytes at %#x: %s (expected %s)' % (off, got.hex(), old.hex()))
    b[off:off+4] = new
open(dst, 'wb').write(b)
print('bluetoothd patched:', dst)
PY
chmod +x "$SRC/usr/sbin/bluetoothd"

echo "=== point bluetoothd plist at /redwood binary ==="
python3 - "$SRC/LaunchDaemons/com.apple.bluetoothd.plist" <<'PY'
import plistlib, sys
p = sys.argv[1]
d = plistlib.load(open(p, 'rb'))
args = d.get('ProgramArguments') or ['/usr/sbin/bluetoothd']
args[0] = '/redwood/usr/sbin/bluetoothd'
d['ProgramArguments'] = args
d['RunAtLoad'] = True
with open(p, 'wb') as f:
    plistlib.dump(d, f, fmt=plistlib.FMT_BINARY)
print('bluetoothd plist:', d['ProgramArguments'], 'RunAtLoad', d['RunAtLoad'])
PY

echo "=== enable wifid (registers com.apple.wifi.manager at runtime) ==="
python3 - "$SRC/LaunchDaemons/com.apple.wifid.plist" <<'PY'
import plistlib, sys
p = sys.argv[1]
d = plistlib.load(open(p, 'rb'))
d['Disabled'] = False
d['RunAtLoad'] = True
with open(p, 'wb') as f:
    plistlib.dump(d, f, fmt=plistlib.FMT_BINARY)
print('wifid plist Disabled:', d.get('Disabled'), 'RunAtLoad:', d.get('RunAtLoad'))
PY

echo "=== repack APFS ==="
cd "$L"
python3 ../tools/apfs/mkapfs.py -z --plain fw -o root-daily.settings.apfs redwood=root-daily.settings 2>&1 | tail -8
sha256sum root-daily.settings.apfs
cp root-daily.settings.apfs "$OUT"
sha256sum "$OUT"
ls -lh "$OUT"
echo "SETTINGS_ROOT_OK"
