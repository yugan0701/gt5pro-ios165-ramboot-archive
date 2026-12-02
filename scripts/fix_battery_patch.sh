#!/bin/bash
set -euo pipefail
SRC=/root/gt5pro-build/refs/HackiOS-Ace5/xnu-src/xnu-8796.121.2/bsd/dev/redwood_battery.c
python3 - "$SRC" <<'PY'
import sys
p=sys.argv[1]
s=open(p).read()
# remove non-existent field
s=s.replace('\t\tbs.current_ma = battery_current_ma;\n','',1)
# remove redundant forward decl (header already declares redwood_battery_report)
s=s.replace('struct redwood_battery_state;                       /* from sys/redwood_input.h */\nextern void redwood_battery_report(const struct redwood_battery_state *b);\n\n','',1)
open(p,'w').write(s)
print('fixed')
PY
echo '=== 最终补丁片段 ==='
grep -n -B4 -A18 "Feed the iOS power source" "$SRC"
echo '=== 前向声明检查 ==='
grep -n "struct redwood_battery_state;\|extern void redwood_battery_report" "$SRC" || echo 'none (uses header)'
echo FIX_OK
