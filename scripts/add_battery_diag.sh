#!/bin/bash
set -euo pipefail
SRC=/root/gt5pro-build/refs/HackiOS-Ace5/xnu-src/xnu-8796.121.2/bsd/dev/redwood_battery.c
python3 - "$SRC" <<'PY'
import sys
p=sys.argv[1]
s=open(p).read()
old='''		battery_failures++;
		return;
	}'''
new='''		battery_failures++;
		if (battery_failures <= 4) {
			printf("battery: snapshot fail: magic=%#llx ver=%u size=%u seq=%u flags=%#x soc=%d\\n",
			    (unsigned long long)sample.magic, sample.version, sample.size, sample.sequence,
			    sample.flags, sample.soc_percent);
		}
		return;
	}'''
if old not in s: raise SystemExit('anchor not found')
s=s.replace(old,new,1)
open(p,'w').write(s)
print('diag added')
PY
grep -n -A8 "snapshot fail" "$SRC"
echo DIAG_OK
