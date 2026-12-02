#!/bin/bash
# Build a clean deliverable archive from C:\gt5boot.
# Scope: delivery baseline + docs + all scripts + representative logs.
# Payload binaries are kept locally under archive/payload but excluded from git.
set -euo pipefail
SRC=/mnt/c/gt5boot
DST=/mnt/c/gt5boot/archive
rm -rf "$DST"
mkdir -p "$DST"/{docs,firmware,scripts,logs,payload}

cp_doc(){ [ -s "$SRC/$1" ] && cp -f "$SRC/$1" "$DST/docs/" || echo "skip doc: $1"; }
cp_fw(){  [ -s "$SRC/$1" ] && cp -f "$SRC/$1" "$DST/firmware/" || echo "skip fw: $1"; }
cp_log(){ [ -s "$SRC/$1" ] && cp -f "$SRC/$1" "$DST/logs/" || echo "skip log: $1"; }
cp_pay(){ [ -s "$SRC/$1" ] && cp -f "$SRC/$1" "$DST/payload/" || echo "skip payload: $1"; }

# --- docs ---
for f in \
  README-修复总览.md \
  物理出声-魅族21图栈移植方案.md \
  GPU修复进度存档-20261130-1935.md \
  WiFi验证报告.md ; do cp_doc "$f"; done

# --- firmware / boot baseline (no payload) ---
for f in boot.img boot.json boot.battery.json BootShim.bin BootShim.elf ; do cp_fw "$f"; done

# --- all top-level scripts (.sh / .py) ---
n=0
while IFS= read -r -d '' f; do cp -f "$f" "$DST/scripts/"; n=$((n+1)); done < <(find "$SRC" -maxdepth 1 -type f \( -name '*.sh' -o -name '*.py' \) -print0)
echo "scripts copied: $n"

# --- representative final-join logs (one per verified module) ---
for f in \
  final-join.delivery.nospoof.log \
  final-join.delivery.iphone143.log \
  final-join.display.final.gpu.log \
  final-join.display.phase3.log \
  final-join.display.b.hz120.log \
  final-join.identity.iphone143.log \
  final-join.battmgr.log \
  final-join.battery.dualcell.log \
  final-join.buttons.final.log \
  final-join.settings.v2.log \
  final-join.cpufreq-dynamic-final.log \
  final-join.gpu-render.log \
  final-join.xiaomi2.log \
  final-join.p0.log \
  final-join.p1.log \
  final-join.p2.log \
  final-join.gpr.log \
  final-join.speaker.log \
  final-join.display.final.log ; do cp_log "$f"; done

# --- all small final-run*.log (runner transcripts) ---
while IFS= read -r -d '' f; do cp -f "$f" "$DST/logs/"; done < <(find "$SRC" -maxdepth 1 -type f -name 'final-run*.log' -print0)

# --- payload binaries: local archive only, never published ---
for f in \
  run-payload.battmgr.bin \
  run-payload.battmgr.a9.bin \
  run-payload.display.final.bin \
  run-payload.display.final.gpu.bin \
  boot.img.iphone143.spoof.disabled ; do cp_pay "$f"; done

# --- .gitignore: payload excluded from GitHub ---
cat > "$DST/.gitignore" <<'EOF'
# Local-only payload binaries — never published
payload/
# Runtime caches
__pycache__/
*.pyc
.DS_Store
EOF

# --- checksum manifest ---
( cd "$DST" && find . -type f -not -path './payload/*' -not -name 'SHA256SUMS.txt' -print0 \
    | sort -z | xargs -0 sha256sum > SHA256SUMS.txt )
( cd "$DST/payload" && sha256sum * > SHA256SUMS.local-only.txt )

echo "=== archive tree ==="
du -sh "$DST" "$DST"/* | sort -h
echo "=== file counts ==="
for d in docs firmware scripts logs payload; do printf '%-10s %s\n' "$d" "$(find "$DST/$d" -type f | wc -l)"; done
echo "=== done ==="
