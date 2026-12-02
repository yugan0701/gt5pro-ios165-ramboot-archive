#!/bin/bash
# Repack root.apfs after injecting com.apple.bluetoothd.plist.
# Does NOT touch wpa_supplicant (already in place) or the kernel.
set -e
L=/root/gt5pro-build/refs/HackiOS-Ace5/local
cd "$L"

echo "=== confirm injected plist present ==="
ls -l root-daily/LaunchDaemons/com.apple.bluetoothd.plist
python3 - <<'PY'
import plistlib
p="/root/gt5pro-build/refs/HackiOS-Ace5/local/root-daily/LaunchDaemons/com.apple.bluetoothd.plist"
d=plistlib.load(open(p,'rb'))
print("Label:",d['Label'],"Program:",d['ProgramArguments'],"RunAtLoad:",d['RunAtLoad'])
PY

echo "=== repack APFS ==="
python3 ../tools/apfs/mkapfs.py -z --plain fw -o root-daily.desktop.apfs redwood=root-daily 2>&1 | tail -5
sha256sum root-daily.desktop.apfs

echo "=== sync to staging ==="
cp root-daily.desktop.apfs /mnt/c/gt5boot/root.apfs
sha256sum /mnt/c/gt5boot/root.apfs
ls -l /mnt/c/gt5boot/root.apfs
echo "REPACK_BT_OK"
