#!/bin/bash
set -euo pipefail
L=/root/gt5pro-build/refs/HackiOS-Ace5/local
SRC=$L/root-daily.settings
python3 - "$SRC/LaunchDaemons/com.apple.wifid.plist" <<'PY'
import plistlib, sys
p = sys.argv[1]
d = plistlib.load(open(p, 'rb'))
d['Disabled'] = False
d['RunAtLoad'] = True
env = d.get('EnvironmentVariables') or {}
env.pop('DYLD_INSERT_LIBRARIES', None)
if env:
    d['EnvironmentVariables'] = env
else:
    d.pop('EnvironmentVariables', None)
with open(p, 'wb') as f:
    plistlib.dump(d, f, fmt=plistlib.FMT_BINARY)
print('wifid Disabled', d.get('Disabled'), 'RunAtLoad', d.get('RunAtLoad'), 'env', d.get('EnvironmentVariables'))
PY
LINE='/redwood/usr/lib/libppmquiet.dylib wifid'
grep -qF "$LINE" "$SRC/etc/inject.conf" || echo "$LINE" >> "$SRC/etc/inject.conf"
echo '=== inject.conf ==='
cat "$SRC/etc/inject.conf"
