#!/bin/bash
# 用 arbiter-v7 按钮驱动替换 redwood_buttons.c（GT5 Pro / 魅族21 同平台）
set -e
R=/root/gt5pro-build/refs/HackiOS-Ace5/xnu-src/xnu-8796.121.2/bsd/dev
DST=$R/redwood_buttons.c
SRC=/mnt/c/gt5boot/redwood_buttons_v7.c

echo "=== 备份当前源码 ==="
TS=$(date +%s)
cp -a "$DST" "$DST.bak.v7patch.$TS"
echo "backup: $DST.bak.v7patch.$TS"

echo "=== 安装 v7 驱动 ==="
cp -f "$SRC" "$DST"
sha256sum "$DST"
grep -n "ARB_CORE_PHYS\|ARB_VERSION_7\|step 5: watching" "$DST" | head

echo "=== V7_PATCH_OK ==="
