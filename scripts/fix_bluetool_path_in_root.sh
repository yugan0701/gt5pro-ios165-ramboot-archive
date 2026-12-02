#!/bin/bash
# Point the BlueTool launchd job at the patched binary in root.apfs (/redwood)
# instead of the unpatched one in system.apfs (/usr/sbin on md0).
set -euo pipefail
ROOT=/root/gt5pro-build/refs/HackiOS-Ace5
L=$ROOT/local/root-daily
P=$L/LaunchDaemons/com.apple.BlueTool.plist

echo "=== restore original system.apfs ==="
cp -a "$ROOT/local/system-metal.apfs" /mnt/c/gt5boot/system.apfs
sha256sum /mnt/c/gt5boot/system.apfs

echo "=== patch BlueTool plist to /redwood path ==="
cp -a "$P" "$P.bak.path.$(date +%s)"
python3 - "$P" <<'PY'
import plistlib, sys
p = sys.argv[1]
d = plistlib.load(open(p, 'rb'))
print('before:', d['ProgramArguments'])
d['ProgramArguments'][0] = '/redwood/usr/sbin/BlueTool'
plistlib.dump(d, open(p, 'wb'), fmt=plistlib.FMT_BINARY)
print('after: ', d['ProgramArguments'])
PY

echo "=== confirm patched binary present in rootfs ==="
python3 - <<'PY'
p = '/root/gt5pro-build/refs/HackiOS-Ace5/local/root-daily/usr/sbin/BlueTool'
b = open(p, 'rb').read()
print('patch byte:', b[0x16474:0x16478].hex(' '))
assert b[0x16474:0x16478] == bytes.fromhex('28 00 80 52')
PY

echo "=== repack root.apfs ==="
bash /mnt/c/gt5boot/repack_root_bt.sh 2>&1 | tail -8

echo "FIX_BLUETOOL_PATH_OK"
