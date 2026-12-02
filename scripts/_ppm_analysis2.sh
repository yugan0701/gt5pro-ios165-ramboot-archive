#!/bin/bash
set -e
mkdir -p /tmp/gt5inspect && cd /tmp/gt5inspect
7z x -y /mnt/c/gt5boot/system.apfs usr/sbin/wifid >/dev/null 2>&1
echo "=== wifid 中 NSLog / os_log 符号引用 ==="
strings -a usr/sbin/wifid | grep -E '^_?(NSLog|os_log|os_log_with_type|_os_log_internal|NSLogv)$' | sort -u
echo "=== wifid 中 PPM 调用相关符号 ==="
strings -a usr/sbin/wifid | grep -iE 'PPMClient|setupIOKitUserClient|admissionCheck|ppm' | grep -E '^_' | sort -u | head -40
echo "=== wifid 里 'PPM Error' 前缀是否由 wifid 自己打印 ==="
strings -a -t x usr/sbin/wifid | grep -iE 'PPM Error' | head
echo DONE
