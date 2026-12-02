#!/bin/bash
# GT5BT_SECURITYD: bluetoothd writes its BLE Identity Root to the keychain;
# without securityd every SecKeychain call returns -25291 and bluetoothd exits
# with reason=130. Inject the stock iOS 16.5 securityd job + binary and a
# writable /private/var/Keychains directory into the Ace5 daily root volume.
set -e
ROOT=/root/gt5pro-build/refs/HackiOS-Ace5
IOSSR=$ROOT/ios165/rootfs
L=$ROOT/local/root-daily
TS=$(date +%s)

echo "=== backup ==="
cp -a "$L/LaunchDaemons" "$L/LaunchDaemons.bak.securityd.$TS"

echo "=== inject securityd plist ==="
cp "$IOSSR/System/Library/LaunchDaemons/com.apple.securityd.plist" "$L/LaunchDaemons/com.apple.securityd.plist"
chmod 644 "$L/LaunchDaemons/com.apple.securityd.plist"

echo "=== inject securityd binary ==="
mkdir -p "$L/usr/libexec"
cp "$IOSSR/usr/libexec/securityd" "$L/usr/libexec/securityd"
chmod 755 "$L/usr/libexec/securityd"
# Same ldid treatment as the other injected system binaries, if available.
LDID=$(command -v ldid || true)
if [ -n "$LDID" ]; then
  "$LDID" -S "$L/usr/libexec/securityd" || echo "ldid -S failed (non-fatal)"
fi

echo "=== create Keychains directory ==="
mkdir -p "$L/private/var/Keychains"
chmod 700 "$L/private/var/Keychains"
chown 501:501 "$L/private/var/Keychains" 2>/dev/null || true
# A mirror at /var/Keychains matches the path securityd/bluetoothd use when
# /var is not a symlink in this minimal volume.
mkdir -p "$L/var/Keychains"
chmod 700 "$L/var/Keychains"
chown 501:501 "$L/var/Keychains" 2>/dev/null || true

echo "=== verify ==="
python3 - <<'PY'
import plistlib,os
p="/root/gt5pro-build/refs/HackiOS-Ace5/local/root-daily/LaunchDaemons/com.apple.securityd.plist"
d=plistlib.load(open(p,'rb'))
print("Label:",d['Label'],"Program:",d['ProgramArguments'],"User:",d.get('UserName'),"Group:",d.get('GroupName'))
print("Binary:",os.path.getsize("/root/gt5pro-build/refs/HackiOS-Ace5/local/root-daily/usr/libexec/securityd"))
print("Keychains dir exists:",os.path.isdir("/root/gt5pro-build/refs/HackiOS-Ace5/local/root-daily/private/var/Keychains"))
PY
echo "SECURITYD_INJECT_OK"
