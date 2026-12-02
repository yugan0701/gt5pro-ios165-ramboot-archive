#!/usr/bin/env python3
"""P0: read-only apps-SMMU diagnostic probe (boot-arg smmudiag=1).

Maps the apps SMMU at 0x15000000, reads IDR0/IDR1/IDR2/CR0 and enumerates
the stream-match groups that cover the audio DSP SIDs (0x1001/0x1081/0x1061).
Reads only: no SMMU register is written, no GLINK/GPR command is sent, no
shared memory is handed to the DSP. This is the same shape as Meizu21 D309
and cannot hang or reset the phone.
"""
import sys
p = sys.argv[1]
s = open(p).read()

marker = "/* ---- GPR/AudioReach"
# The A9-restored source has no GPR block; anchor before the steps marker instead.
marker = "/* ---- the steps, and their end ----------------------------------------------------------------------- */"
assert marker in s, "anchor not found"

p0 = r'''/* ---- P0: read-only apps SMMU diagnostic (boot-arg smmudiag=1) --------------------------------------- */
/* Meizu21 D309: before giving the DSP any shared memory, look (read only) at how the apps SMMU routes
 * the audio DMA streams. GT5 Pro's msm-audio-ion declares SID 0x1001 (mask 0x80 -> 0x1081) and 0x1061,
 * SMMU mask 0x0f, IOVA pool 0x10000000. If those streams have no match group, the DSP reading AP memory
 * faults as an unmatched stream -> SoC reset (the 900e we hit). Nothing here writes an SMMU register. */
static void
smmu_diag(void)
{
	const vm_offset_t smmu = 0x15000000;
	const vm_size_t size = 0x2000;
	volatile uint32_t *base;

	uint32_t on = 0;
	if (!PE_parse_boot_argn("smmudiag", &on, sizeof(on)) || on != 1)
		return;

	base = (volatile uint32_t *)ml_io_map_unmappable(smmu, size, VM_WIMG_WCOMB);
	if (!base) {
		tell("adsp: smmudiag: cannot map apps SMMU at %#x\n", (uint32_t)smmu);
		return;
	}

	const uint32_t idr0 = base[0x20 / 4];   /* NUMSMR, etc. */
	const uint32_t idr1 = base[0x24 / 4];   /* NUMCB, page count */
	const uint32_t idr2 = base[0x28 / 4];   /* address widths */
	const uint32_t cr0 = base[0];
	const unsigned nsmr = idr0 & 0xff;
	tell("adsp: smmudiag: apps SMMU IDR0 %#x IDR1 %#x IDR2 %#x CR0 %#x, %u stream match groups, %u context banks\n",
	    idr0, idr1, idr2, cr0, nsmr, idr1 & 0xff);
	tell("adsp: smmudiag: CR0 GFIE(bit2)=%u USFCFG(bit10)=%u\n", (cr0 >> 2) & 1u, (cr0 >> 10) & 1u);

	unsigned valid = 0, trans = 0, byp = 0, flt = 0, shown = 0;
	for (unsigned i = 0; i < nsmr && i < 128; i++) {
		const uint32_t smr = base[0x800 / 4 + i];
		if (!(smr & 0x80000000u))
			continue;                       /* group not valid */
		valid++;
		const uint32_t s2cr = base[0xc00 / 4 + i];
		const unsigned type = (s2cr >> 16) & 3u;
		if (type == 0) trans++; else if (type == 1) byp++; else flt++;
		const uint32_t id = smr & 0x7fff;
		const uint32_t mask = (smr >> 16) & 0x7fff;
		/* audio-looking: matches SID 0x1001, 0x1081 or 0x1061, or the 0x1000/0x10xx band */
		const bool audio = (((0x1001u ^ id) & ~mask & 0x7fffu) == 0) ||
		    (((0x1081u ^ id) & ~mask & 0x7fffu) == 0) ||
		    (((0x1061u ^ id) & ~mask & 0x7fffu) == 0) ||
		    ((id & 0x7f00u) == 0x1000u);
		if (audio && shown < 24) {
			shown++;
			tell("adsp: smmudiag: group %u SMR %#x (id %#x mask %#x) S2CR %#x type %s cb %u\n",
			    i, smr, id, mask, s2cr,
			    type == 0 ? "translate" : (type == 1 ? "bypass" : "FAULT"),
			    s2cr & 0xff);
		}
	}
	tell("adsp: smmudiag: %u valid groups: %u translate, %u bypass, %u fault; %u audio-looking listed\n",
	    valid, trans, byp, flt, shown);
	tell("adsp: smmudiag: READ-ONLY DONE (no register written, no graph, no shared memory)\n");
}

'''
s = s.replace(marker, p0 + marker, 1)

old = "\t\tbattmgr_start();                /* (how the battery is, from the DSP; battmgr=0: not asked) */\n"
new = old + "\t\tsmmu_diag();                    /* boot-arg smmudiag=1: read-only apps SMMU scan (P0) */\n"
assert old in s, "call site not found"
s = s.replace(old, new, 1)

open(p, 'w').write(s)
print('P0_SMMUDIAG_PATCH_OK')
