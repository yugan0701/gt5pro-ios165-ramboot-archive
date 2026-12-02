#!/bin/bash
set -euo pipefail
SRC=/root/gt5pro-build/refs/HackiOS-Ace5/xnu-src/xnu-8796.121.2/bsd/dev/redwood_battery.c
python3 - "$SRC" <<'PY'
import sys
p=sys.argv[1]
s=open(p).read()
bad='''			    "action=%d (%llu reads, %llu failed)
",'''
good='''			    "action=%d (%llu reads, %llu failed)\\n",'''
if bad not in s: raise SystemExit('bad printf anchor not found')
s=s.replace(bad,good,1)
open(p,'w').write(s)
print('printf fixed')
PY
sed -n '181,186p' "$SRC"
echo FIX_PRINTF_OK
