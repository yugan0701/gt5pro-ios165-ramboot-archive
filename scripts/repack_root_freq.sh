#!/bin/bash
set -e
L=/root/gt5pro-build/refs/HackiOS-Ace5/local
SRC=/root/gt5pro-build/wpa-ios16/bin/wpa_supplicant
DST="$L/root-daily/bin/wpa_supplicant"

# 备份旧 wpa
cp -a "$DST" "$DST.bak.prefreq.$(date +%s)"
# 替换新 wpa
cp "$SRC" "$DST"
chmod 755 "$DST"
echo "=== 新 wpa 就位 ==="
sha256sum "$DST"

# 更新 conf 补全 DFS（虽然被 FREQ_ALL 覆盖，保持一致）
C="$L/root-daily/etc/wpa_supplicant.conf"
cp -a "$C" "$C.bak.prefreq.$(date +%s)"
python3 - "$C" <<'PY'
import sys
p=sys.argv[1]
s=open(p,encoding='utf-8').read()
old='freq_list=2412 2417 2422 2427 2432 2437 2442 2447 2452 2457 2462 2467 2472 5180 5200 5220 5240 5260 5280 5300 5320 5500 5745 5765 5785 5805 5825'
new='freq_list=2412 2417 2422 2427 2432 2437 2442 2447 2452 2457 2462 2467 2472 5180 5200 5220 5240 5260 5280 5300 5320 5340 5360 5380 5400 5420 5440 5460 5480 5500 5520 5540 5560 5580 5600 5620 5640 5660 5680 5700 5745 5765 5785 5805 5825'
if old in s:
    s=s.replace(old,new,1)
    open(p,'w',encoding='utf-8').write(s)
    print("conf patched with full DFS")
else:
    print("conf pattern not exact; leaving as-is")
PY
cat "$C"

# 重打包 APFS
echo "=== 重打包 APFS ==="
cd "$L"
python3 ../tools/apfs/mkapfs.py -z --plain fw -o root-daily.desktop.apfs redwood=root-daily 2>&1 | tail -5
echo "=== 新 APFS SHA ==="
sha256sum root-daily.desktop.apfs

# 同步到中转 ASCII 路径
cp root-daily.desktop.apfs /mnt/c/gt5boot/root.apfs
echo "=== 中转 SHA ==="
sha256sum /mnt/c/gt5boot/root.apfs
ls -l /mnt/c/gt5boot/root.apfs
echo "REPACK_OK"
