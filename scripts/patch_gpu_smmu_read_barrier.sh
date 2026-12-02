#!/bin/bash
# Mirror meizu21 adapter access ordering: every SMMU MMIO load is followed by
# 'dmb oshld' and logged via a750_read (which also honors ace5_gpu_pause).
# Previous run read SMR0/S2CR0 fine but aborted on S2CR1 (+0xc04) with a tight
# a750_rd loop. This pins down whether it is a read ordering/timing issue.
set -euo pipefail
F=/root/gt5pro-build/refs/HackiOS-Ace5/xnu-src/xnu-8796.121.2/bsd/dev/giulia_adreno.c
BAK=/root/gt5pro-build/refs/HackiOS-Ace5/xnu-src/xnu-8796.121.2/bsd/dev/giulia_adreno.c.bak.readbar.$$
cp -a "$F" "$BAK"
echo "backup: $BAK"

python3 - "$F" <<'PY'
import sys
p=sys.argv[1]
s=open(p).read()
MARK='meizu21 read barrier'
if MARK in s:
    print('already patched')
    sys.exit(0)

old='''        uint32_t smr0=a750_read(smmu,0x800,"GPU_SMMU_SMR0");
        uint32_t s2cr0=a750_read(smmu,0xc00,"GPU_SMMU_S2CR0");
        a750_log("ace5-gpu: first stream pair SMR0=%#x S2CR0=%#x\\n",smr0,s2cr0);
        for (unsigned i=1;i<count;i++) {
            a750_log("ace5-gpu: SMR[%u]=%#x S2CR=%#x\\n",i,
                a750_rd(smmu,0x800+4*i),a750_rd(smmu,0xc00+4*i));
        }'''
new='''        /* meizu21 read barrier: each SMMU MMIO load is separated by dmb oshld.
         * The previous tight a750_rd loop read SMR0/S2CR0 then aborted on
         * S2CR1 (+0xc04); replicate the adapter ordering exactly. */
        uint32_t smr0=a750_read(smmu,0x800,"GPU_SMMU_SMR0");
        __asm__ volatile("dmb oshld" ::: "memory");
        uint32_t s2cr0=a750_read(smmu,0xc00,"GPU_SMMU_S2CR0");
        __asm__ volatile("dmb oshld" ::: "memory");
        a750_log("ace5-gpu: first stream pair SMR0=%#x S2CR0=%#x\\n",smr0,s2cr0);
        for (unsigned i=1;i<count;i++) {
            uint32_t smr=a750_read(smmu,0x800+4*i,"GPU_SMMU_SMR");
            __asm__ volatile("dmb oshld" ::: "memory");
            uint32_t s2cr=a750_read(smmu,0xc00+4*i,"GPU_SMMU_S2CR");
            __asm__ volatile("dmb oshld" ::: "memory");
            a750_log("ace5-gpu: SMR[%u]=%#x S2CR=%#x\\n",i,smr,s2cr);
        }'''
assert old in s
s=s.replace(old,new,1)
open(p,'w').write(s)
print('patched',p)
PY

grep -n -E "dmb oshld|GPU_SMMU_SMR\"|meizu21 read barrier" "$F" | head -20
