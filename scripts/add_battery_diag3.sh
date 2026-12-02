#!/bin/bash
set -euo pipefail
SRC=/root/gt5pro-build/refs/HackiOS-Ace5/xnu-src/xnu-8796.121.2/bsd/dev/redwood_battery.c
python3 - "$SRC" <<'PY'
import sys
p=sys.argv[1]
s=open(p).read()
old='''			printf("battery: SOC=%d%%%s, V=%d mV, I=%d mA, T=%d C, battery=%d charger=%d charging=%d "
			    "action=%d (%llu reads, %llu failed)\\n", battery_soc_percent,
			    battery_soc_estimated ? " (voltage estimate)" : "", battery_voltage_mv,
			    battery_current_ma, battery_temperature_c, battery_present, battery_charger_present,
			    battery_charging, battery_charger_action, battery_updates, battery_failures);'''
new='''			printf("battery: SOC=%d%%%s, V=%d mV, I=%d mA, T=%d C, battery=%d charger=%d charging=%d "
			    "action=%d (%llu reads, %llu failed) raw: magic=%#llx ver=%u size=%u seq=%u flags=%#x soc=%d\\n",
			    battery_soc_percent, battery_soc_estimated ? " (voltage estimate)" : "", battery_voltage_mv,
			    battery_current_ma, battery_temperature_c, battery_present, battery_charger_present,
			    battery_charging, battery_charger_action, battery_updates, battery_failures,
			    (unsigned long long)shared_battery->magic, shared_battery->version, shared_battery->size,
			    shared_battery->sequence, shared_battery->flags, shared_battery->soc_percent);'''
if old not in s: raise SystemExit('anchor not found')
s=s.replace(old,new,1)
open(p,'w').write(s)
print('diag3 added')
PY
grep -n -A6 "raw: magic" "$SRC"
echo DIAG3_OK
