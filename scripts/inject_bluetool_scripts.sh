#!/bin/bash
# GT5BT_D254: BlueTool cannot find a builtin firmware script for this platform
# (log: "getFirmwarePosForPlatform fwPos = -1", "No WiFi - Iteration 0/1").
# It looks for /etc/bluetool/<ProductHash>.boot.script first. The kernel has
# already downloaded rampatch/NVM, so a minimal meizu21-style script that
# powers the transport, resets HCI and returns is enough.
set -e
L=/root/gt5pro-build/refs/HackiOS-Ace5/local/root-daily
P=fd079b298144a7deb4d7c87fef3eb474d8f0e7eb
mkdir -p "$L/private/etc/bluetool"
cat > "$L/private/etc/bluetool/$P.boot.script" <<'EOF'
power on
device -D
wake on
msleep 100
hci reset
wake off
EOF
cat > "$L/private/etc/bluetool/$P.init.script" <<'EOF'
msleep 1
EOF
cat > "$L/private/etc/bluetool/$P.deepsleep.script" <<'EOF'
wake off
EOF
chmod 644 "$L/private/etc/bluetool/$P."*.script
echo "=== scripts ==="
for f in "$L/private/etc/bluetool/$P.boot.script" "$L/private/etc/bluetool/$P.init.script" "$L/private/etc/bluetool/$P.deepsleep.script"; do echo "--- $f"; cat "$f"; done
echo "BLUETOOL_SCRIPTS_OK"
