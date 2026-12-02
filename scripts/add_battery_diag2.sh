#!/bin/bash
set -euo pipefail
SRC=/root/gt5pro-build/refs/HackiOS-Ace5/xnu-src/xnu-8796.121.2/bsd/dev/redwood_battery.c
python3 - "$SRC" <<'PY'
import sys
p=sys.argv[1]
s=open(p).read()
# unconditional diagnostic right after mapping, before the magic check
old='''	page = ml_io_map((vm_offset_t)(shared_pa & ~(LOADER_PAGE_SIZE - 1)), LOADER_PAGE_SIZE);
	shared_battery = (volatile struct loader_battery *)(page + (shared_pa & (LOADER_PAGE_SIZE - 1)));
	if (shared_battery->magic != LOADER_BATTERY_MAGIC'''
new='''	page = ml_io_map((vm_offset_t)(shared_pa & ~(LOADER_PAGE_SIZE - 1)), LOADER_PAGE_SIZE);
	shared_battery = (volatile struct loader_battery *)(page + (shared_pa & (LOADER_PAGE_SIZE - 1)));
	printf("BATTERYDIAG: page=%#lx shared_pa=%#llx magic=%#llx ver=%u size=%u seq=%u flags=%#x soc=%d\\n",
	    (unsigned long)page, (unsigned long long)shared_pa,
	    (unsigned long long)shared_battery->magic, shared_battery->version, shared_battery->size,
	    shared_battery->sequence, shared_battery->flags, shared_battery->soc_percent);
	if (shared_battery->magic != LOADER_BATTERY_MAGIC'''
if old not in s: raise SystemExit('anchor not found')
s=s.replace(old,new,1)
open(p,'w').write(s)
print('diag2 added')
PY
grep -n -A5 "BATTERYDIAG" "$SRC"
echo DIAG2_OK
