#!/bin/bash
set -euo pipefail
SRC=/root/gt5pro-build/refs/HackiOS-Ace5/xnu-src/xnu-8796.121.2/bsd/dev/redwood_battery.c
python3 - "$SRC" <<'PY'
import sys,re
p=sys.argv[1]
s=open(p).read()
# remove snapshot-fail diagnostic block
s=re.sub(r'\n\t\tif \(battery_failures <= 4\) \{\n\t\t\tprintf\("battery: snapshot fail:.*?\n\t\t\}\n', '\n', s, flags=re.S)
# remove BATTERYDIAG startup block
s=re.sub(r'\n\tprintf\("BATTERYDIAG:.*?soc=%d\\n",\n\t    \(unsigned long\)page,.*?shared_battery->soc_percent\);\n', '\n', s, flags=re.S)
# restore clean status line (remove raw: suffix)
s=re.sub(r'"action=%d \(%llu reads, %llu failed\) raw: magic=%#llx ver=%u size=%u seq=%u flags=%#x soc=%d\\n",',
         '"action=%d (%llu reads, %llu failed)\\n",', s)
s=re.sub(r'\n\t\t\t    battery_charging, battery_charger_action, battery_updates, battery_failures,\n\t\t\t    \(unsigned long long\)shared_battery->magic, shared_battery->version, shared_battery->size,\n\t\t\t    shared_battery->sequence, shared_battery->flags, shared_battery->soc_percent\);',
         '\n\t\t\t    battery_charging, battery_charger_action, battery_updates, battery_failures);', s)
open(p,'w').write(s)
print('cleaned')
PY
echo '=== 残留诊断检查 ==='
grep -n -iE "BATTERYDIAG|snapshot fail|raw: magic" "$SRC" || echo 'clean'
echo '=== 保留的核心桥接 ==='
grep -n -A3 "Feed the iOS power source" "$SRC" | head -6
echo CLEAN_OK
