#!/bin/bash
# v3: v2 + silence the cosmetic PPM log in wifid via an injected dylib.
# Keeps original signed wifid/bluetoothd; only adds a dylib + env var.
set -euo pipefail

L=/root/gt5pro-build/refs/HackiOS-Ace5/local
SRC=$L/root-daily.settings
OUT=/mnt/c/gt5boot/root.apfs.settings.v3
DYLIB=/root/gt5boot-work/libppmquiet.dylib

echo "=== install ppm quiet dylib ==="
mkdir -p "$SRC/usr/lib"
cp -a "$DYLIB" "$SRC/usr/lib/libppmquiet.dylib"
chmod 644 "$SRC/usr/lib/libppmquiet.dylib"

echo "=== ensure wifid enabled + inject dylib via env ==="
python3 - "$SRC/LaunchDaemons/com.apple.wifid.plist" <<'PY'
import plistlib, sys
p=sys.argv[1]
d=plistlib.load(open(p,'rb'))
d['Disabled']=False
d['RunAtLoad']=True
env=d.get('EnvironmentVariables') or {}
insert='/redwood/usr/lib/libppmquiet.dylib'
old=env.get('DYLD_INSERT_LIBRARIES','')
parts=[x for x in old.split(':') if x]
if insert not in parts: parts.append(insert)
env['DYLD_INSERT_LIBRARIES']=':'.join(parts)
d['EnvironmentVariables']=env
with open(p,'wb') as f: plistlib.dump(d,f,fmt=plistlib.FMT_BINARY)
print('wifid Disabled',d.get('Disabled'),'RunAtLoad',d.get('RunAtLoad'),'env',d['EnvironmentVariables'])
PY

echo "=== verify bluetoothd v2 injection intact ==="
python3 - "$SRC/LaunchDaemons/com.apple.bluetoothd.plist" <<'PY'
import plistlib,sys
d=plistlib.load(open(sys.argv[1],'rb'))
print('bt',d.get('ProgramArguments'),d.get('EnvironmentVariables'))
PY
grep -q 'libbtpower' "$SRC/etc/inject.conf" && echo 'inject.conf btpower ok'

echo "=== repack APFS ==="
cd "$L"
python3 ../tools/apfs/mkapfs.py -z --plain fw -o root-daily.settings.v3.apfs redwood=root-daily.settings 2>&1 | tail -8
sha256sum root-daily.settings.v3.apfs
cp root-daily.settings.v3.apfs "$OUT"
sha256sum "$OUT"
ls -lh "$OUT"
echo SETTINGS_V3_ROOT_OK
