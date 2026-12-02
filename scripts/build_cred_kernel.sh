#!/bin/bash
# 增量重编内核（凭证 boot-arg 读取已同步到编译树）
set -uo pipefail
ROOT=/root/gt5pro-build/refs/HackiOS-Ace5
LOG=/mnt/c/gt5boot/build-cred-kernel.log
: > "$LOG"
cd "$ROOT" || { echo "cd failed" | tee -a "$LOG"; exit 1; }
echo "=== build start $(date) ===" | tee -a "$LOG"
./xnu-build.sh -j"$(nproc)" -k >> "$LOG" 2>&1
rc=$?
echo "BUILD_RC=$rc" | tee -a "$LOG"
echo "=== errors ===" | tee -a "$LOG"
grep -inE 'error:|fatal error|undefined symbol|ld: |cannot find' "$LOG" | head -40 | tee -a "$LOG"
K="$ROOT/xnu-src/xnu-8796.121.2/BUILD/obj/DEVELOPMENT_ARM64_BCM2837/mach.development.bcm2837"
if [ -f "$K" ]; then
  echo "=== kernel ===" | tee -a "$LOG"
  stat -c '%n %s %y' "$K" | tee -a "$LOG"
  sha256sum "$K" | tee -a "$LOG"
  # 部署到 out 供打包
  cp -f "$K" "$ROOT/out/giulia-kernel/mach.ace5-public"
  echo "=== deployed mach.ace5-public ===" | tee -a "$LOG"
  sha256sum "$ROOT/out/giulia-kernel/mach.ace5-public" | tee -a "$LOG"
else
  echo "ERROR: kernel not produced" | tee -a "$LOG"
fi
echo "BUILD_DONE rc=$rc" | tee -a "$LOG"
exit $rc
