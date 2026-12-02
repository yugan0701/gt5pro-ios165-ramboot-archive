#!/bin/bash
# GT5BT_D250: surface BlueTool's own os_log lines so its exit(1) reason is
# visible in the staged kernel log. Mirror meizu21's prepare-apfs-bootstrap:
# OS_ACTIVITY_DT_MODE=YES + OS_ACTIVITY_MODE=debug, stdout/stderr to console.
set -e
P=/root/gt5pro-build/refs/HackiOS-Ace5/local/root-daily/LaunchDaemons/com.apple.BlueTool.plist
B=/root/gt5pro-build/refs/HackiOS-Ace5/local/root-daily/LaunchDaemons/com.apple.bluetoothd.plist
TS=$(date +%s)
cp -a "$P" "$P.bak.debug.$TS"
cp -a "$B" "$B.bak.debug.$TS"
python3 - "$P" "$B" <<'PY'
import plistlib,sys
for p in sys.argv[1:]:
    d=plistlib.load(open(p,'rb'))
    env=d.setdefault('EnvironmentVariables',{})
    env['OS_ACTIVITY_DT_MODE']='YES'
    env['OS_ACTIVITY_MODE']='debug'
    d['StandardOutPath']='/dev/console'
    d['StandardErrorPath']='/dev/console'
    plistlib.dump(d,open(p,'wb'),fmt=plistlib.FMT_BINARY)
    print(p, d['Label'], env)
PY
echo "BLUETOOL_DEBUGLOG_OK"
