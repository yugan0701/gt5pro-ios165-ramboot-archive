#!/usr/bin/env python3
"""P1: apps-SMMU takeover for the audio DSP streams (boot-arg smmutakeover=1).

Based on ace5_wifi_hw.cpp's a5w_step_smmu() (already proven on this exact
phone/SMMU) and Meizu21's MeizuAmp.inc auSetup() (D330 GFIE-off first).
Difference from both: page tables and buffers are allocated page-by-page with
kmem_alloc(kernel_map,...) and their physical frames read back with kvtophys()
(== ml_vtophys), so NO physically-contiguous DMA block is required. SIDs
0x1001/0x1081/0x1061 (audio) are taken over; buffer is mapped at IOVA 0x10000000.

P1 BOUNDARY: it only sets the SMMU up and reads registers back. It does NOT
hand the buffer to the DSP, open a GPR graph, or send any command. So the DSP
never accesses the buffer during P1. This proves the takeover itself is safe.
"""
import sys
p = sys.argv[1]
s = open(p).read()

marker = "/* ---- the steps, and their end ----------------------------------------------------------------------- */"
assert marker in s, "anchor not found"

p1 = r'''/* ---- P1: apps-SMMU takeover for audio SIDs (boot-arg smmutakeover=1) ----------------------------------- */
/* P0 proved the audio SIDs (0x1001/0x1081/0x1061) have NO stream-match group: any DSP access faults as an
 * unmatched stream. With CR0.GFIE=1 (P0 read CR0 0x290406) that fault is a global interrupt nobody handles
 * -> the 900e we hit. Meizu21 D330 turns GFIE off first (faults recorded, not fatal); then D310-style a
 * context bank is taken over per stream with our own page tables, mapping a buffer at IOVA 0x10000000.
 * This is the C / ml_vtophys form: every 4K page of the tables and buffer is allocated on its own with
 * kmem_alloc and its physical frame read with kvtophys, so no contiguous physical memory is needed.
 * Taken from ace5_wifi_hw.cpp a5w_step_smmu() (running on this phone already) and Meizu21 MeizuAmp.inc. */
#define P1_SMMU_PHYS   0x15000000ULL
#define P1_SMMU_SIZE   0xd0000ULL
#define P1_TAB_PAGES   16
#define P1_BUF_PAGES   16
#define P1_IOVA_BASE   0x10000000ULL
#define P1_TCR2_VMEM   /* TCR2 */ 1u

struct p1_plan { unsigned slot, bank, pages; uint32_t smr, s2cr; int reuse; const char *error; };

static inline uint32_t p1_rd(volatile uint32_t *b, unsigned o) { return b[o / 4]; }
static inline void p1_wr(volatile uint32_t *b, unsigned o, uint32_t v) {
	b[o / 4] = v;
	__asm__ volatile("dsb sy" ::: "memory");
}
static unsigned p1_addr_bits(unsigned c) {
	switch (c) {
	case 0: return 32; case 1: return 36; case 2: return 40;
	case 3: return 42; case 4: return 44; case 5: return 48;
	default: return 0;
	}
}
/* Pure-C port of SmmuTakeover.h planUfsSmmuBank() (that header is C++ and cannot be included here). */
static struct p1_plan p1_plan_bank(uint16_t stream, uint64_t dma, uint64_t bytes, volatile uint32_t *b, unsigned fromTop)
{
	struct p1_plan p;
	unsigned count, banks, i, matches;
	uint32_t idr0, idr1, idr2, sctlr;

	memset(&p, 0, sizeof(p)); p.slot = 0xffffffffU;
	idr0 = p1_rd(b, 0x20); idr2 = p1_rd(b, 0x28); count = idr0 & 255u;
	if (!(idr0 & (1U << 30)) || !(idr2 & (1U << 12))) { p.error = "AArch64 stage1 unsupported"; return p; }
	for (unsigned sh = 0; sh <= 8; sh += 4) {
		unsigned bits = p1_addr_bits((idr2 >> sh) & 15u);
		if (!bits || !bytes || dma >= (1ULL << bits) || bytes > (1ULL << bits) - dma) {
			p.error = "DMA beyond SMMU width"; return p;
		}
	}
	idr1 = p1_rd(b, 0x24); banks = idr1 & 255u;
	p.pages = 1U << (((idr1 >> 28) & 7u) + 1u);
	if ((idr1 >> 31) || !count || p.pages > 128 || banks < 2 || banks > 128 ||
	    (p.pages + banks) * 4096u > 0xd0000u) { p.error = "SMMU geometry"; return p; }
	if (count > 128) count = 128;
	if (fromTop >= banks - 1) { p.error = "no free context bank"; return p; }
	p.bank = banks - 1 - fromTop;
	matches = 0;
	for (i = 0; i < count; i++) {
		uint32_t smr = p1_rd(b, 0x800 + 4 * i);
		uint32_t mask, s2cr;
		int match, ourBank;
		if (!(smr & 0x80000000U)) { if (!p.reuse) p.slot = i; continue; }
		s2cr = p1_rd(b, 0xc00 + 4 * i); mask = (smr >> 16) & 0x7fffu;
		match = (((smr ^ stream) & 0xffffu & ~mask) == 0);
		ourBank = (((s2cr >> 16) & 3u) == 0 && (s2cr & 255u) == p.bank);
		if (match) {
			if (++matches > 1 || mask || !ourBank) {
				p.slot = i; p.smr = smr; p.s2cr = s2cr; p.error = "conflicting stream"; return p;
			}
			p.reuse = 1; p.slot = i;
		} else if (ourBank) {
			p.slot = i; p.smr = smr; p.s2cr = s2cr; p.error = "context bank in use"; return p;
		}
	}
	sctlr = p1_rd(b, (p.pages + p.bank) * 4096u);
	if ((sctlr & 1u) || (p.reuse && (sctlr || p1_rd(b, 0x1000 + 4 * p.bank) != 0x10000u ||
	    (p1_rd(b, 0x1800 + 4 * p.bank) & ~1U)))) { p.error = "bank not bypass"; return p; }
	if (p.slot == 0xffffffffU) p.error = "no free stream-match group";
	return p;
}
static struct p1_plan p1_plan(uint16_t stream, uint64_t dma, uint64_t bytes, volatile uint32_t *b)
{
	struct p1_plan first = p1_plan_bank(stream, dma, bytes, b, 0);
	unsigned a;
	if (!first.error) return first;
	for (a = 1; a < 8; a++) {
		struct p1_plan n = p1_plan_bank(stream, dma, bytes, b, a);
		if (!n.error) return n;
	}
	return first;
}
/* Pure-C port of configureUfsSmmu(). */
static const char *p1_configure(const struct p1_plan *p, uint16_t stream, volatile uint32_t *b)
{
	unsigned cb;
	if (p->error) return p->error;
	cb = (p->pages + p->bank) * 4096u;
	if (!p->reuse) p1_wr(b, cb, 0);
	if (p1_rd(b, cb)) return "SMMU bypass disable readback";
	if (p1_rd(b, 0x1800 + 4 * p->bank) != 1u) p1_wr(b, 0x1800 + 4 * p->bank, 1);
	if (!p->reuse) p1_wr(b, 0x1000 + 4 * p->bank, 0x10000u);
	if (p1_rd(b, 0x1800 + 4 * p->bank) != 1u || p1_rd(b, 0x1000 + 4 * p->bank) != 0x10000u || p1_rd(b, cb))
		return "SMMU VA64 bypass readback";
	if (!p->reuse) {
		p1_wr(b, 0xc00 + 4 * p->slot, p->bank);
		if (p1_rd(b, 0xc00 + 4 * p->slot) != p->bank) return "SMMU stream context readback";
		p1_wr(b, 0x800 + 4 * p->slot, 0x80000000U | stream);
	}
	if (p1_rd(b, 0x800 + 4 * p->slot) != (0x80000000U | stream) || p1_rd(b, 0xc00 + 4 * p->slot) != p->bank)
		return "SMMU stream mapping readback";
	return NULL;
}

static vm_offset_t p1_tab_va[P1_TAB_PAGES], p1_buf_va[P1_BUF_PAGES];
static uint64_t p1_tab_pa[P1_TAB_PAGES], p1_buf_pa[P1_BUF_PAGES];
static unsigned p1_l3used;

static int p1_map_page(uint64_t iova, uint64_t phys)
{
	volatile uint64_t *l1 = (volatile uint64_t *)p1_tab_va[0];
	unsigned l1i = (unsigned)(iova >> 30) & 511u;
	uint64_t l2pa, l3pa;
	int l2pi = -1, l3pi = -1;
	volatile uint64_t *l2, *l3;
	unsigned l2i, l3i, k, i;

	if (!(l1[l1i] & 1ull)) {
		l1[l1i] = p1_tab_pa[1] | 3ull;              /* L2 page = page 1 */
	}
	l2pa = l1[l1i] & 0x0000fffffffff000ull;
	for (i = 0; i < P1_TAB_PAGES; i++) if (p1_tab_pa[i] == l2pa) { l2pi = (int)i; break; }
	if (l2pi < 0) return -2;
	l2 = (volatile uint64_t *)p1_tab_va[l2pi];
	l2i = (unsigned)(iova >> 21) & 511u;
	if (!(l2[l2i] & 1ull)) {
		if (p1_l3used >= P1_TAB_PAGES) return -3;
		k = p1_l3used++; l2[l2i] = p1_tab_pa[k] | 3ull;
	}
	l3pa = l2[l2i] & 0x0000fffffffff000ull;
	for (i = 0; i < P1_TAB_PAGES; i++) if (p1_tab_pa[i] == l3pa) { l3pi = (int)i; break; }
	if (l3pi < 0) return -4;
	l3 = (volatile uint64_t *)p1_tab_va[l3pi];
	l3i = (unsigned)(iova >> 12) & 511u;
	l3[l3i] = (phys & ~0xfffull) | (1ull << 10) | (2ull << 8) | (1ull << 6) | 3ull;
	return 0;
}

static void
smmu_takeover(void)
{
	volatile uint32_t *b;
	uint32_t on = 0, cr0, g, idr1;
	unsigned nsmr, banks, pages, nbanks = 0, bk[3], i, k;
	const uint16_t sids[3] = { 0x1001, 0x1081, 0x1061 };
	int rc;

	if (!PE_parse_boot_argn("smmutakeover", &on, sizeof(on)) || on != 1)
		return;

	b = (volatile uint32_t *)ml_io_map_unmappable(P1_SMMU_PHYS, P1_SMMU_SIZE, VM_WIMG_WCOMB);
	if (!b) { tell("adsp: smmutakeover: cannot map apps SMMU\n"); return; }

	/* Meizu21 D330: disable the global fault interrupt before any takeover. */
	cr0 = p1_rd(b, 0);
	g = p1_rd(b, 0x48);
	tell("adsp: smmutakeover: CR0 %#x GFIE=%u, pending global fault %#x\n", cr0, (cr0 >> 2) & 1u, g);
	if (g) p1_wr(b, 0x48, g);
	if (cr0 & 4u) p1_wr(b, 0, cr0 & ~4u);
	tell("adsp: smmutakeover: CR0 after GFIE-off %#x\n", p1_rd(b, 0));

	/* Allocate tables and buffer page-by-page; no contiguous DMA memory needed. */
	memset(p1_tab_va, 0, sizeof(p1_tab_va)); memset(p1_tab_pa, 0, sizeof(p1_tab_pa));
	memset(p1_buf_va, 0, sizeof(p1_buf_va)); memset(p1_buf_pa, 0, sizeof(p1_buf_pa));
	for (i = 0; i < P1_TAB_PAGES; i++) {
		if (kmem_alloc(kernel_map, &p1_tab_va[i], PAGE_SIZE, KMA_KOBJECT | KMA_ZERO | KMA_DATA,
		    VM_KERN_MEMORY_IOKIT) != KERN_SUCCESS) { tell("adsp: smmutakeover: no table page %u\n", i); return; }
		p1_tab_pa[i] = (uint64_t)kvtophys(p1_tab_va[i]);
		if (!p1_tab_pa[i]) { tell("adsp: smmutakeover: no phys for table page %u\n", i); return; }
	}
	for (i = 0; i < P1_BUF_PAGES; i++) {
		if (kmem_alloc(kernel_map, &p1_buf_va[i], PAGE_SIZE, KMA_KOBJECT | KMA_ZERO | KMA_DATA,
		    VM_KERN_MEMORY_IOKIT) != KERN_SUCCESS) { tell("adsp: smmutakeover: no buffer page %u\n", i); return; }
		p1_buf_pa[i] = (uint64_t)kvtophys(p1_buf_va[i]);
		if (!p1_buf_pa[i]) { tell("adsp: smmutakeover: no phys for buffer page %u\n", i); return; }
	}
	p1_l3used = 2;   /* page 0 = L1, page 1 = L2, pages 2.. = L3 */
	/* Map the buffer at IOVA 0x10000000, one 4K page at a time. */
	for (i = 0; i < P1_BUF_PAGES; i++) {
		rc = p1_map_page(P1_IOVA_BASE + (uint64_t)i * 4096u, p1_buf_pa[i]);
		if (rc) { tell("adsp: smmutakeover: map page %u failed %d\n", i, rc); return; }
	}
	__asm__ volatile("dsb sy" ::: "memory");
	tell("adsp: smmutakeover: tables %u pages (L1 pa %#llx), buffer %u pages @ IOVA %#llx (L3 used %u)\n",
	    P1_TAB_PAGES, (unsigned long long)p1_tab_pa[0], P1_BUF_PAGES,
	    (unsigned long long)P1_IOVA_BASE, p1_l3used);

	/* Take over one context bank per audio stream. */
	idr1 = p1_rd(b, 0x24); banks = idr1 & 255u; pages = 1U << (((idr1 >> 28) & 7u) + 1u);
	nsmr = p1_rd(b, 0x20) & 255u;
	tell("adsp: smmutakeover: SMMU %u groups %u banks pages %u\n", nsmr, banks, pages);
	for (k = 0; k < 3; k++) {
		struct p1_plan pl = p1_plan(sids[k], P1_IOVA_BASE, P1_BUF_PAGES * 4096u, b);
		const char *e = pl.error ? pl.error : p1_configure(&pl, sids[k], b);
		if (e) { tell("adsp: smmutakeover: stream %#x: %s (slot %u bank %u)\n", sids[k], e, pl.slot, pl.bank); return; }
		tell("adsp: smmutakeover: stream %#x -> group %u bank %u%s\n", sids[k], pl.slot, pl.bank,
		    pl.reuse ? " (reused)" : "");
		{
			int known = 0;
			for (i = 0; i < nbanks; i++) if (bk[i] == pl.bank) known = 1;
			if (!known && nbanks < 3) bk[nbanks++] = pl.bank;
		}
	}

	/* Configure each context bank for stage-1 translate with our page tables. */
	for (k = 0; k < nbanks; k++) {
		unsigned cb = (pages + bk[k]) * 4096u;
		uint64_t t;
		if (p1_rd(b, cb)) { tell("adsp: smmutakeover: bank %u not bypass\n", bk[k]); return; }
		p1_wr(b, cb + 0x10, 1);                      /* TCR2: PASize 36 bits */
		*(volatile uint64_t *)((volatile uint8_t *)b + cb + 0x20) = p1_tab_pa[0] | ((uint64_t)bk[k] << 48);
		__asm__ volatile("dsb sy" ::: "memory");
		*(volatile uint64_t *)((volatile uint8_t *)b + cb + 0x28) = 0;
		__asm__ volatile("dsb sy" ::: "memory");
		p1_wr(b, cb + 0x30, 32u | (2u << 12) | (1u << 23));  /* TCR: T0SZ 32, 4K, EPD1 */
		p1_wr(b, cb + 0x38, 0x0000ff44u); p1_wr(b, cb + 0x3c, 0);  /* MAIR */
		p1_wr(b, cb + 0x58, p1_rd(b, cb + 0x58));    /* clear faults */
		t = (uint64_t)p1_rd(b, cb + 0x20) | ((uint64_t)p1_rd(b, cb + 0x24) << 32);
		if (t != (p1_tab_pa[0] | ((uint64_t)bk[k] << 48))) {
			tell("adsp: smmutakeover: bank %u TTBR0 readback %#llx != %#llx\n", bk[k],
			    (unsigned long long)t, (unsigned long long)(p1_tab_pa[0] | ((uint64_t)bk[k] << 48)));
			return;
		}
	}
	/* TLBI: invalidate each bank. */
	for (k = 0; k < nbanks; k++) {
		unsigned cb = (pages + bk[k]) * 4096u;
		p1_wr(b, cb + 0x610, bk[k]); p1_wr(b, cb + 0x7f0, 0);
		for (i = 0; i < 10000 && (p1_rd(b, cb + 0x7f4) & 1u); i++) ;
	}
	/* Enable translation. */
	for (k = 0; k < nbanks; k++) {
		unsigned cb = (pages + bk[k]) * 4096u;
		p1_wr(b, cb, 1u | 2u | 4u | 0x20u | (1u << 12));  /* M,TRE,AFE,CFRE,ASIDPNE; no IRQ */
		if (!(p1_rd(b, cb) & 1u)) { tell("adsp: smmutakeover: bank %u SCTLR readback failed\n", bk[k]); return; }
	}
	/* Poll faults: faults are recorded (GFIE off), not fatal. */
	{
		unsigned faults = 0;
		for (k = 0; k < nbanks; k++) {
			unsigned cb = (pages + bk[k]) * 4096u;
			uint32_t fsr = p1_rd(b, cb + 0x58);
			if (fsr & 0xc00001feu) {
				tell("adsp: smmutakeover: bank %u fault FSR %#x FAR %#llx\n", bk[k], fsr,
				    (unsigned long long)((uint64_t)p1_rd(b, cb + 0x60) | ((uint64_t)p1_rd(b, cb + 0x64) << 32)));
				p1_wr(b, cb + 0x58, fsr); faults++;
			}
		}
		g = p1_rd(b, 0x48);
		if (g) { tell("adsp: smmutakeover: global fault %#x\n", g); p1_wr(b, 0x48, g); faults++; }
		tell("adsp: smmutakeover: TAKEOVER OK: banks %u, faults %u, buffer NOT handed to DSP\n", nbanks, faults);
	}
}

'''

s = s.replace(marker, p1 + marker, 1)

old = "\t\tsmmu_diag();                    /* boot-arg smmudiag=1: read-only apps SMMU scan (P0) */\n"
new = old + "\t\tsmmu_takeover();                /* boot-arg smmutakeover=1: apps SMMU takeover for audio SIDs (P1) */\n"
assert old in s, "call site not found"
s = s.replace(old, new, 1)

open(p, 'w').write(s)
print('P1_SMMU_TAKEOVER_PATCH_OK')
