#!/bin/bash
# GT5BT_BLUETOOL: bluetoothd boots the chip through the com.apple.BlueTool
# MachService. The job and binary exist in the iOS 16.5 rootfs but were not
# injected into the Ace5 daily volume, so bluetoothd logged
# "failed lookup: name = com.apple.BlueTool, error = 3" and reported
# "BlueTool timed out running boot script!" in a tight loop.
set -e
ROOT=/root/gt5pro-build/refs/HackiOS-Ace5
IOSSR=$ROOT/ios165/rootfs
L=$ROOT/local/root-daily
TS=$(date +%s)

echo "=== backup ==="
cp -a "$L/LaunchDaemons" "$L/LaunchDaemons.bak.bluetool.$TS"

echo "=== inject BlueTool plist ==="
cp "$IOSSR/System/Library/LaunchDaemons/com.apple.BlueTool.plist" "$L/LaunchDaemons/com.apple.BlueTool.plist"
chmod 644 "$L/LaunchDaemons/com.apple.BlueTool.plist"

echo "=== inject BlueTool binary ==="
mkdir -p "$L/usr/sbin"
cp "$IOSSR/usr/sbin/BlueTool" "$L/usr/sbin/BlueTool"
chmod 755 "$L/usr/sbin/BlueTool"
LDID=$(command -v ldid || true)
if [ -n "$LDID" ]; then
  "$LDID" -S "$L/usr/sbin/BlueTool" || echo "ldid -S failed (non-fatal)"
fi

echo "=== verify ==="
python3 - <<'PY'
import plistlib,os
p="/root/gt5pro-build/refs/HackiOS-Ace5/local/root-daily/LaunchDaemons/com.apple.BlueTool.plist"
d=plistlib.load(open(p,'rb'))
print("Label:",d['Label'],"Program:",d['ProgramArguments'],"MachService:",list(d['MachServices']))
print("Binary:",os.path.getsize("/root/gt5pro-build/refs/HackiOS-Ace5/local/root-daily/usr/sbin/BlueTool"))
PY
echo "BLUETOOL_INJECT_OK"
