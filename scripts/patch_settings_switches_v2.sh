#!/bin/bash
# v2: keep original signed bluetoothd, inject a tiny runtime patch dylib via
# the existing kernel injection mechanism. Avoids NOT_CODESIGNED/keychain breakage.
set -euo pipefail

L=/root/gt5pro-build/refs/HackiOS-Ace5/local
SRC=$L/root-daily.settings
OUT=/mnt/c/gt5boot/root.apfs.settings.v2
DYLIB=/root/gt5boot-work/libbtpower.dylib

echo "=== restore original bluetoothd binary ==="
rm -f "$SRC/usr/sbin/bluetoothd"

echo "=== install runtime patch dylib ==="
mkdir -p "$SRC/usr/lib"
cp -a "$DYLIB" "$SRC/usr/lib/libbtpower.dylib"
chmod 644 "$SRC/usr/lib/libbtpower.dylib"

echo "=== kernel-inject into bluetoothd ==="
grep -q 'libbtpower.dylib' "$SRC/etc/inject.conf" || echo '/redwood/usr/lib/libbtpower.dylib bluetoothd' >> "$SRC/etc/inject.conf"
cat "$SRC/etc/inject.conf"

echo "=== restore bluetoothd plist to signed system binary ==="
python3 - "$SRC/LaunchDaemons/com.apple.bluetoothd.plist" <<'PY'
import plistlib, sys
p=sys.argv[1]
d=plistlib.load(open(p,'rb'))
d['ProgramArguments']=['/usr/sbin/bluetoothd']
d['RunAtLoad']=True
env=d.get('EnvironmentVariables') or {}
env['DYLD_INSERT_LIBRARIES']='/redwood/usr/lib/libbtpower.dylib'
d['EnvironmentVariables']=env
with open(p,'wb') as f: plistlib.dump(d,f,fmt=plistlib.FMT_BINARY)
print('plist:',d['ProgramArguments'],'env:',d['EnvironmentVariables'])
PY

echo "=== confirm wifid still enabled ==="
python3 - "$SRC/LaunchDaemons/com.apple.wifid.plist" <<'PY'
import plistlib,sys
d=plistlib.load(open(sys.argv[1],'rb'))
print('wifid Disabled',d.get('Disabled'),'RunAtLoad',d.get('RunAtLoad'))
PY

echo "=== repack APFS ==="
cd "$L"
python3 ../tools/apfs/mkapfs.py -z --plain fw -o root-daily.settings.v2.apfs redwood=root-daily.settings 2>&1 | tail -8
sha256sum root-daily.settings.v2.apfs
cp root-daily.settings.v2.apfs "$OUT"
sha256sum "$OUT"
ls -lh "$OUT"
echo "SETTINGS_V2_ROOT_OK"
