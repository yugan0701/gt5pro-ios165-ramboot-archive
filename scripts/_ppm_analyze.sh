#!/bin/bash
set -e
mkdir -p /tmp/gt5inspect
cd /tmp/gt5inspect
7z x -y /mnt/c/gt5boot/system.apfs usr/sbin/wifid >/dev/null 2>&1
BASE=System/Cryptexes/OS/System/Library/Caches/com.apple.dyld/dyld_shared_cache_arm64
7z x -y /mnt/c/gt5boot/system.apfs "$BASE.31" >/dev/null 2>&1
F=/tmp/gt5inspect/$BASE.31
echo "=== PPM Error 周边字符串（找 service 类名 / client 名） ==="
strings -a -t x "$F" | awk '$1>="db3100" && $1<="db3400"' | head -80
echo "=== wifid 依赖库 ==="
python3 - <<'PY'
import struct
p='/tmp/gt5inspect/usr/sbin/wifid'
b=open(p,'rb').read()
ncmds=struct.unpack_from('<I',b,16)[0]; off=32
for i in range(ncmds):
    cmd,sz=struct.unpack_from('<II',b,off)
    if cmd in (0xc,0x8000001c):
        no=struct.unpack_from('<I',b,off+8)[0]
        print(b[off+no:off+sz].split(b'\0')[0].decode('utf8','replace'))
    off+=sz
PY
echo DONE
