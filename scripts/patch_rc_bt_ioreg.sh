#!/bin/bash
# Add IOService-plane ioreg dumps to the boot diagnostic script so the next
# validation log proves whether the published bluetooth services are visible.
set -e
F=/root/gt5pro-build/refs/HackiOS-Ace5/local/root-daily/etc/rc.jobs
cp -a "$F" "$F.bak.btioservice.$(date +%s)"
python3 - "$F" <<'PY'
import sys
p=sys.argv[1]
s=open(p,encoding='utf-8').read()
if 'GT5BT_IOSERVICE_IOREG' in s:
    print('already patched')
    sys.exit(0)
s += '''# GT5BT_IOSERVICE_IOREG
/usr/sbin/ioreg -l -p IOService -n bluetooth
/usr/sbin/ioreg -l -p IOService -n marconi-bt
/usr/sbin/ioreg -l -p IODeviceTree -n bluetooth
'''
open(p,'w',encoding='utf-8').write(s)
print('patched',p)
PY
chmod 777 "$F"
cat "$F"
echo "RC_IOREG_PATCH_OK"
