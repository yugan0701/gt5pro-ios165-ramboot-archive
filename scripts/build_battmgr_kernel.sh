#!/bin/bash
# Build battmgr/ADSP-recovery kernel on the delivery baseline.
# Changes vs delivered mach.ace5-public: IPCC 0x408000 -> 0x406000 (pineapple, per DTB).
# Everything else (SMEM/ADSP memory/RPMh/TZ) already in the tree.
set -euo pipefail
ROOT=/root/gt5pro-build/refs/HackiOS-Ace5
SRC=$ROOT/xnu-src/xnu-8796.121.2/bsd/dev/redwood_adsp.c
TS=$(date +%s)

echo "=== [1/5] backup pristine source ==="
cp -a "$SRC" "$SRC.pre-battmgr.$TS"
cp -a "$ROOT/out/giulia-kernel/mach.ace5-public" "$ROOT/out/giulia-kernel/mach.ace5-public.bak.pre-battmgr.$TS"
echo "backed up with TS=$TS"

echo "=== [2/5] patch IPCC address 0x408000 -> 0x406000 ==="
python3 - <<'PY'
p = "/root/gt5pro-build/refs/HackiOS-Ace5/xnu-src/xnu-8796.121.2/bsd/dev/redwood_adsp.c"
s = open(p).read()
old = 'static struct block ipcc = { "ipcc", 0x00408000, 0x1000 };'
new = 'static struct block ipcc = { "ipcc", 0x00406000, 0x1000 };  /* pineapple: qcom,ipcc@406000 */'
assert old in s, "IPCC line not found"
s = s.replace(old, new, 1)
open(p, "w").write(s)
print("IPCC patched")
PY
grep -n 'static struct block ipcc' "$SRC"

echo "=== [3/5] build kernel ==="
cd "$ROOT"
source xnu-env.sh
export PATH="$XNUDEPS/host/bin:$PATH"
bash xnu-build.sh -j8 2>&1 | tail -25

echo "=== [4/5] install kernel ==="
K=$(find "$XNU_SRC/BUILD/obj" -name 'mach.*.unstripped' -type f 2>/dev/null | head -1)
echo "built kernel: $K"
if [ -z "$K" ]; then echo "ERROR: no kernel built"; exit 3; fi
cp -f "$K" "$ROOT/out/giulia-kernel/mach.ace5-battmgr"
sha256sum "$ROOT/out/giulia-kernel/mach.ace5-battmgr"

echo "=== [5/5] done ==="
echo "KERNEL=$ROOT/out/giulia-kernel/mach.ace5-battmgr"
echo "TS=$TS"
