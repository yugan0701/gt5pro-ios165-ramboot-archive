#!/bin/bash
# Trace JOIN_REQUEST delivery and stop the generation gate from swallowing it.
set -e
F=/root/gt5pro-build/refs/Ath12kWifi/userspace/driver_sheng.c
cp -a "$F" "$F.bak.shengtrace.$(date +%s)"
python3 - "$F" <<'PY'
import sys
p=sys.argv[1]
s=open(p,encoding='utf-8').read()

old='''  if (frontend) {
    if (view->header.generation < driver->generation) return;
    driver->generation = view->header.generation;'''
new='''  if (frontend) {
    fprintf(stderr, "NWJOIN: sheng_event op=%u gen=%llu drv_gen=%llu\\n",
            operation, (unsigned long long)view->header.generation,
            (unsigned long long)driver->generation);
    /* A fresh JOIN_REQUEST must reach the frontend even if the module reused
     * an older generation number after a reconnect; only stale non-join
     * events are dropped. */
    if (view->header.generation < driver->generation &&
        operation != NW_CONTROL_JOIN_REQUEST) return;
    driver->generation = view->header.generation;'''
assert old in s, 'sheng frontend anchor missing'
s=s.replace(old,new,1)

open(p,'w',encoding='utf-8').write(s)
print('SHENG_PATCH_OK')
PY
grep -n 'NWJOIN' "$F"
