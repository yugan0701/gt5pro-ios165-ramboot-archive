#!/bin/bash
# Port the Meizu21 SM8650 GPU bus-gate sequence into the Ace5 A750 probe.
# Mirrors GpuBusProbe.h hgb_probe(): release GCC CFG/MEM HWCG bit1, raise the
# gpu_cc_hlos1_vote_gpu_smmu bit0, wait for bit31 to clear, and restore on exit.
set -euo pipefail
F=/root/gt5pro-build/refs/HackiOS-Ace5/xnu-src/xnu-8796.121.2/bsd/dev/giulia_adreno.c
BAK=/root/gt5pro-build/refs/HackiOS-Ace5/xnu-src/xnu-8796.121.2/bsd/dev/giulia_adreno.c.bak.meizugate.$$
cp -a "$F" "$BAK"
echo "backup: $BAK"

python3 - "$F" <<'PY'
import sys
p=sys.argv[1]
s=open(p).read()
MARK='a750_meizu_gate'
if MARK in s:
    print('already patched')
    sys.exit(0)

helper = r'''
/* Meizu21 SM8650 GPU bus gate (board/components GpuBusProbe.h):
 * the SMMU stream table is only readable while the HLOS SMMU clock vote
 * has acknowledged (bit31 clear) and the GCC HWCG overrides are released.
 * Every touched field is restored when the probe leaves the owned window. */
static uint32_t a750_meizu_cfg, a750_meizu_mem, a750_meizu_vote;
static bool a750_meizu_owned;
static bool a750_meizu_gate(vm_offset_t gcc, vm_offset_t cc)
{
    a750_meizu_cfg=a750_rd(gcc,0x71004);
    a750_meizu_mem=a750_rd(gcc,0x71010);
    a750_meizu_vote=a750_rd(cc,0x7000);
    a750_bits(gcc,0x71004,2,0);
    a750_bits(gcc,0x71010,2,0);
    a750_bits(cc,0x7000,1,1);
    bool gates=a750_poll(gcc,0x71004,0x80000001,1) &&
               a750_poll(gcc,0x71010,0x80000001,1);
    bool vote=a750_poll(cc,0x7000,0x80000001,1);
    a750_log("ace5-gpu: Meizu gate CFG %#x->%#x MEM %#x->%#x VOTE %#x->%#x gates=%u vote=%u\n",
             a750_meizu_cfg,a750_rd(gcc,0x71004),a750_meizu_mem,a750_rd(gcc,0x71010),
             a750_meizu_vote,a750_rd(cc,0x7000),gates,vote);
    a750_meizu_owned=true;
    return gates && vote;
}
static void a750_meizu_gate_restore(vm_offset_t gcc, vm_offset_t cc)
{
    if (!a750_meizu_owned) return;
    a750_bits(gcc,0x71004,2,a750_meizu_cfg&2);
    a750_bits(gcc,0x71010,2,a750_meizu_mem&2);
    a750_bits(cc,0x7000,1,a750_meizu_vote&1);
    a750_log("ace5-gpu: Meizu gate restored CFG=%#x MEM=%#x VOTE=%#x\n",
             a750_rd(gcc,0x71004),a750_rd(gcc,0x71010),a750_rd(cc,0x7000));
    a750_meizu_owned=false;
}
'''
anchor='static bool a750_probe(void)\n'
assert anchor in s
s=s.replace(anchor,helper+'\n'+anchor,1)

anchor2='''    a750_log("ace5-gpu: stage 4 complete; counter delta=%u; no firmware or commands submitted\\n",after-before);
    if (stage>=5) {'''
replace2='''    a750_log("ace5-gpu: stage 4 complete; counter delta=%u; no firmware or commands submitted\\n",after-before);
    if (stage>=6 && !a750_meizu_gate(gcc,cc)) {
        a750_log("ace5-gpu: Meizu gate failed; SMMU stream table not touched\\n");
        goto clocks_off;
    }
    if (stage>=5) {'''
assert anchor2 in s
s=s.replace(anchor2,replace2,1)

anchor3='''clocks_off:
    while (changed) {'''
replace3='''clocks_off:
    a750_meizu_gate_restore(gcc,cc);
    while (changed) {'''
assert anchor3 in s
s=s.replace(anchor3,replace3,1)
open(p,'w').write(s)
print('patched',p)
PY

grep -n "a750_meizu_gate" "$F" | head -20
