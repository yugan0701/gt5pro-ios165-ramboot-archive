#!/bin/bash
# Allow the loader's UEFI charger (battery=1) on the giulia profile too.
# GT5 Pro / pineapple uses HACKIOS_GIULIA but shares redwood's PMIC/charger layout,
# so the platform gate in charger_start() was wrongly excluding it.
set -euo pipefail
L=/root/gt5pro-build/refs/HackiOS-Ace5/xnuloader/loader.c
cp -a "$L" "$L.bak.charger.$(date +%s)"
python3 - "$L" <<'PY'
import sys
p=sys.argv[1]
s=open(p).read()
old='''	if (charger_enabled || PLAT != &platform_redwood) {
		return;
	}'''
new='''	if (charger_enabled) {
		return;
	}
	/* GT5 Pro builds with HACKIOS_GIULIA but has the same PMIC charger stack as
	 * redwood; the charger DXEs are located by GUID, not by the platform profile. */
#ifndef HACKIOS_GIULIA
	if (PLAT != &platform_redwood) {
		return;
	}
#endif'''
if old not in s: raise SystemExit('anchor not found')
s=s.replace(old,new,1)
open(p,'w').write(s)
print('charger gate patched')
PY
sed -n '2198,2215p' "$L"
echo CHARGER_GIULIA_PATCH_OK
