#!/bin/bash
# GT5Pro GPU stage6: release GCC_GPU_SNOC_DVM_GFX_CBCR halt before reading SMMU S2CR.
# meizu21 guard (hcw_guard / hgb_probe) requires 0x171018 bit31 == 0.
# On this phone cold boot leaves DVM=0x80000001 (halted); CFG/MEM were released
# by the previous meizu gate but DVM was never touched -> S2CR +0xc00 external abort.
set -euo pipefail
F=/root/gt5pro-build/refs/HackiOS-Ace5/xnu-src/xnu-8796.121.2/bsd/dev/giulia_adreno.c
BAK=/root/gt5pro-build/refs/HackiOS-Ace5/xnu-src/xnu-8796.121.2/bsd/dev/giulia_adreno.c.bak.dvmgate.$$
cp -a "$F" "$BAK"
echo "backup: $BAK"

python3 - "$F" <<'PY'
import sys
p=sys.argv[1]
s=open(p).read()
MARK='a750_meizu_dvm'
if MARK in s:
    print('already patched')
    sys.exit(0)

# 1) static state: add dvm
old='static uint32_t a750_meizu_cfg, a750_meizu_mem, a750_meizu_vote;'
new='static uint32_t a750_meizu_cfg, a750_meizu_mem, a750_meizu_dvm, a750_meizu_vote;'
assert old in s
s=s.replace(old,new,1)

# 2) gate: save / release / poll DVM
old='''    a750_meizu_cfg=a750_rd(gcc,0x71004);
    a750_meizu_mem=a750_rd(gcc,0x71010);
    a750_meizu_vote=a750_rd(cc,0x7000);
    a750_bits(gcc,0x71004,2,0);
    a750_bits(gcc,0x71010,2,0);
    a750_bits(cc,0x7000,1,1);
    bool gates=a750_poll(gcc,0x71004,0x80000001,1) &&
               a750_poll(gcc,0x71010,0x80000001,1);'''
new='''    a750_meizu_cfg=a750_rd(gcc,0x71004);
    a750_meizu_mem=a750_rd(gcc,0x71010);
    a750_meizu_dvm=a750_rd(gcc,0x71018);
    a750_meizu_vote=a750_rd(cc,0x7000);
    a750_bits(gcc,0x71004,2,0);
    a750_bits(gcc,0x71010,2,0);
    /* GT5Pro-specific: DVM branch is still halted on cold boot. meizu21
     * assumes it is already released; here we must clear HWCG bit1 to let
     * bit31 (halt) drop before SMMU S2CR reads. */
    a750_bits(gcc,0x71018,2,0);
    a750_bits(cc,0x7000,1,1);
    bool gates=a750_poll(gcc,0x71004,0x80000001,1) &&
               a750_poll(gcc,0x71010,0x80000001,1) &&
               a750_poll(gcc,0x71018,0x80000001,1);'''
assert old in s
s=s.replace(old,new,1)

# 3) gate log includes DVM
old='''    a750_log("ace5-gpu: Meizu gate CFG %#x->%#x MEM %#x->%#x VOTE %#x->%#x gates=%u vote=%u\\n",
             a750_meizu_cfg,a750_rd(gcc,0x71004),a750_meizu_mem,a750_rd(gcc,0x71010),
             a750_meizu_vote,a750_rd(cc,0x7000),gates,vote);'''
new='''    a750_log("ace5-gpu: Meizu gate CFG %#x->%#x MEM %#x->%#x DVM %#x->%#x VOTE %#x->%#x gates=%u vote=%u\\n",
             a750_meizu_cfg,a750_rd(gcc,0x71004),a750_meizu_mem,a750_rd(gcc,0x71010),
             a750_meizu_dvm,a750_rd(gcc,0x71018),
             a750_meizu_vote,a750_rd(cc,0x7000),gates,vote);'''
assert old in s
s=s.replace(old,new,1)

# 4) restore DVM
old='''    a750_bits(gcc,0x71004,2,a750_meizu_cfg&2);
    a750_bits(gcc,0x71010,2,a750_meizu_mem&2);
    a750_bits(cc,0x7000,1,a750_meizu_vote&1);
    a750_log("ace5-gpu: Meizu gate restored CFG=%#x MEM=%#x VOTE=%#x\\n",
             a750_rd(gcc,0x71004),a750_rd(gcc,0x71010),a750_rd(cc,0x7000));'''
new='''    a750_bits(gcc,0x71004,2,a750_meizu_cfg&2);
    a750_bits(gcc,0x71010,2,a750_meizu_mem&2);
    a750_bits(gcc,0x71018,2,a750_meizu_dvm&2);
    a750_bits(cc,0x7000,1,a750_meizu_vote&1);
    a750_log("ace5-gpu: Meizu gate restored CFG=%#x MEM=%#x DVM=%#x VOTE=%#x\\n",
             a750_rd(gcc,0x71004),a750_rd(gcc,0x71010),a750_rd(gcc,0x71018),a750_rd(cc,0x7000));'''
assert old in s
s=s.replace(old,new,1)

# 5) stage6: split SMR/S2CR reads into explicit diagnostic reads BEFORE loop
old='''        unsigned count=id0&0xff;
        if (count>128) goto clocks_off;
        for (unsigned i=0;i<count;i++) {
            a750_log("ace5-gpu: SMR[%u]=%#x S2CR=%#x\\n",i,
                a750_rd(smmu,0x800+4*i),a750_rd(smmu,0xc00+4*i));
        }'''
new='''        unsigned count=id0&0xff;
        if (count>128) goto clocks_off;
        /* Read the first pair with full logging so the exact faulting offset
         * is known even if a later MMIO load aborts. */
        uint32_t smr0=a750_read(smmu,0x800,"GPU_SMMU_SMR0");
        uint32_t s2cr0=a750_read(smmu,0xc00,"GPU_SMMU_S2CR0");
        a750_log("ace5-gpu: first stream pair SMR0=%#x S2CR0=%#x\\n",smr0,s2cr0);
        for (unsigned i=1;i<count;i++) {
            a750_log("ace5-gpu: SMR[%u]=%#x S2CR=%#x\\n",i,
                a750_rd(smmu,0x800+4*i),a750_rd(smmu,0xc00+4*i));
        }'''
assert old in s
s=s.replace(old,new,1)

open(p,'w').write(s)
print('patched',p)
PY

grep -n -E "a750_meizu_dvm|GPU_SMMU_SMR0|first stream pair" "$F" | head -20
