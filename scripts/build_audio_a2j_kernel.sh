#!/bin/bash
# A2j = A2i + K90-style RPMh v3 TCS transaction.
# A2i's rails() used redwood's fixed v2 offsets (WAIT=0x10 CTRL=0x14 STATUS=0x18
# ENABLED=0x1c CMD=0x30+20*n), never touched RSC_IRQ_ENABLE, and hardcoded TCS0
# with status==0 as idle. pineapple/SM8650 RSC is v3; K90's annibale_rpmh.c proves
# the correct offsets are WAIT=0x20 CTRL=0x24 STATUS=0x28 ENABLED=0x2c
# CMD=0x34+24*n, IRQ_ENABLE must be set before trigger and restored after, and
# an idle TCS has status != 0 among TCS0..2.
# Source restored after build. Delivery kernel untouched.
set -uo pipefail
ROOT=/root/gt5pro-build/refs/HackiOS-Ace5
SRC=$ROOT/xnu-src/xnu-8796.121.2/bsd/dev/redwood_adsp.c
BAK=$ROOT/xnu-src/xnu-8796.121.2/bsd/dev/redwood_adsp.c.bak.pre-a2j
OUT=/mnt/c/gt5boot/mach.ace5-a2j
LOG=/mnt/c/gt5boot/build-audio-a2j.log
PATCHOUT=/tmp/a2j_patch.out
: > "$LOG"

cp -f "$SRC" "$BAK"
restore(){ cp -f "$BAK" "$SRC"; }
trap restore EXIT

echo "=== A2j patch $(date) ===" | tee -a "$LOG"
python3 - "$SRC" > "$PATCHOUT" 2>&1 <<'PY'
import sys, re
p = sys.argv[1]
s = open(p).read()

# --- base address / platform corrections inherited from A2i ---
base_repls = [
    ("#define SMEM_PHYS               0x80900000UL",
     "#define SMEM_PHYS               0x81d00000UL"),
    ("#define ADSP_MEMORY             0x86700000u",
     "#define ADSP_MEMORY             0x9df00000u"),
    ("#define ADSP_MEMORY_SIZE        0x04000000u",
     "#define ADSP_MEMORY_SIZE        0x05280000u"),
    ("#define MAX_SEGMENTS            48",
     "#define MAX_SEGMENTS            64"),
    ("static struct block ipcc = { \"ipcc\", 0x00408000, 0x1000 };",
     "static struct block ipcc = { \"ipcc\", 0x00406000, 0x1000 };"),
    ("static struct block rsc = { \"rsc\", 0x18220000, 0x10000 };",
     "static struct block rsc = { \"rsc\", 0x17a20000, 0x10000 };"),
    ("#define CMD_DB_PHYS             0x80860000UL",
     "#define CMD_DB_PHYS             0x81c60000UL"),
    ("(0x80900000), and its items", "(0x81d00000), and its items"),
    ("audio DSP's memory (0x86700000, 64 MB: memory of nobody's",
     "audio DSP's memory (0x9df00000, 82 MB: memory of nobody's"),
]
for a, b in base_repls:
    if a not in s:
        print("PATCH_FAIL base not found: " + repr(a[:80])); sys.exit(1)
    s = s.replace(a, b, 1)

# --- unaligned segment fix inherited from A2i ---
seg_repls = [
    ("""	if ((image.segment[s].at | image.segment[s].memory_size) & 7) {
			printf("adsp: %u: a segment that does not begin and end at a multiple of eight bytes: not written\\n", step);
			ml_io_unmap((vm_offset_t)dsp_memory, ADSP_MEMORY_SIZE);
			return false;
		}
		for (uint32_t i = 0; i < image.segment[s].memory_size; i += 8) {
			to[i / 8] = segment_word(s, i);
		}""",
     """	if (image.segment[s].at & 7) {
			printf("adsp: %u: a segment does not begin at a multiple of eight bytes: not written\\n", step);
			ml_io_unmap((vm_offset_t)dsp_memory, ADSP_MEMORY_SIZE);
			return false;
		}
		uint32_t rounded = (image.segment[s].memory_size + 7) & ~7u;
		for (uint32_t i = 0; i < rounded; i += 8) {
			to[i / 8] = segment_word(s, i);
		}"""),
    ("""		for (uint32_t i = 0; i < image.segment[s].memory_size; i += 8) {
			wrong += from[i / 8] != segment_word(s, i);
		}""",
     """		for (uint32_t i = 0; i < ((image.segment[s].memory_size + 7) & ~7u); i += 8) {
			wrong += from[i / 8] != segment_word(s, i);
		}"""),
]
for a, b in seg_repls:
    if a not in s:
        print("PATCH_FAIL seg not found: " + repr(a[:80])); sys.exit(1)
    s = s.replace(a, b, 1)

# --- add RSC_IRQ_ENABLE macro ---
old = "#define RSC_IRQ_STATUS          (RSC_TCS_BASE + 0x04)   /* a bit per TCS: done */"
new = "#define RSC_IRQ_ENABLE          (RSC_TCS_BASE + 0x00)   /* a bit per TCS: done irq enable */\n#define RSC_IRQ_STATUS          (RSC_TCS_BASE + 0x04)   /* a bit per TCS: done */"
if old not in s:
    print("PATCH_FAIL IRQ_STATUS macro not found"); sys.exit(1)
s = s.replace(old, new, 1)

# --- replace the whole rails() function with K90-style v3-aware transaction ---
start_marker = "/* The two rails at that level (Linux's proxy request), or given back (level 0). True: RPMh has said done. */"
end_marker = "/* ---- step 1: the shared memory --------------------------------------------------------------------- */"
si = s.find(start_marker)
ei = s.find(end_marker)
if si < 0 or ei < 0 or ei <= si:
    print("PATCH_FAIL rails() markers not found: si=%d ei=%d" % (si, ei)); sys.exit(1)
new_rails = r'''/* The two rails at that level (Linux's proxy request), or given back (level 0). True: RPMh has said done.
 * A2j: RSC v3-aware, mirrors K90's annibale_rpmh_tcs_send (IRQ_ENABLE, dynamic offsets, idle TCS scan). */
static bool
rails(uint32_t level)
{
	static const char *const names[2] = { "lcx.lvl", "lmx.lvl" };
	uint32_t addresses[2] = { 0, 0 }, values[2] = { 0, 0 }, done = 0, mask, tcs = 0;
	uint32_t major, off_wait, off_ctrl, off_stat, off_en, off_cmd, stride;
	uint32_t irq_before, ctrl;
	bool idle = false;
	uint64_t began;

	for (unsigned r = 0; r < 2; r++) {
		int position = level == 0 ? 0 : rail_position(names[r], level, &addresses[r]);

		if (level == 0) {
			rail_position(names[r], 0, &addresses[r]);
		}
		if (position < 0 || addresses[r] == 0) {
			printf("adsp: %u: no position for %s at level %u: the rails are not asked\n", step, names[r], level);
			return false;
		}
		values[r] = (uint32_t)position;
	}
	need(&rsc);
	major = (rd(rsc.base) >> 16) & 0xffu;
	off_wait = major >= 3u ? 0x20u : 0x10u;
	off_ctrl = major >= 3u ? 0x24u : 0x14u;
	off_stat = major >= 3u ? 0x28u : 0x18u;
	off_en   = major >= 3u ? 0x2cu : 0x1cu;
	off_cmd  = major >= 3u ? 0x34u : 0x30u;
	stride   = major >= 3u ? 24u : 20u;
	printf("adsp: %u: RSC major %u: wait %#x ctrl %#x stat %#x en %#x cmd %#x stride %u\n", step,
	    major, off_wait, off_ctrl, off_stat, off_en, off_cmd, stride);

	/* An idle TCS has status != 0; the boot loader may leave TCS0 busy. */
	for (unsigned attempt = 0; attempt < 200 && !idle; attempt++) {
		for (unsigned n = 0; n < 3; n++) {
			if (rd(rsc.base + RSC_TCS(n) + off_stat) != 0) {
				tcs = n;
				idle = true;
				break;
			}
		}
		if (!idle) {
			sleep_us(50);
		}
	}
	if (!idle) {
		printf("adsp: %u: no idle TCS: statuses %#x %#x %#x: the rails are not asked\n", step,
		    rd(rsc.base + RSC_TCS(0) + off_stat), rd(rsc.base + RSC_TCS(1) + off_stat),
		    rd(rsc.base + RSC_TCS(2) + off_stat));
		return false;
	}
	printf("adsp: %u: about to ask RPMh, through TCS %u, for lcx.lvl (%#x) = %u and lmx.lvl (%#x) = %u (level %u%s)\n", step,
	    tcs, addresses[0], values[0], addresses[1], values[1], level, level == 0 ? ": given back" : "");
	snprintf(last_write, sizeof(last_write), "step %u asked RPMh for the audio DSP's rails at level %u", step, level);
	mask = (1u << 2) - 1u;
	irq_before = rd(rsc.base + RSC_IRQ_ENABLE);
	ctrl = rd(rsc.base + RSC_TCS(tcs) + off_ctrl);
	wr(rsc.base + RSC_TCS(tcs) + off_ctrl, ctrl & ~TCS_TRIGGER);
	wr(rsc.base + RSC_TCS(tcs) + off_ctrl, ctrl & ~(TCS_TRIGGER | TCS_ACTIVE_MODE));
	wr(rsc.base + RSC_IRQ_CLEAR, 1u << tcs);
	wr(rsc.base + RSC_IRQ_ENABLE, irq_before | (1u << tcs));
	for (unsigned r = 0; r < 2; r++) {
		uint32_t cbase = RSC_TCS(tcs) + off_cmd + r * stride;

		wr(rsc.base + cbase + 0, MSGID_WRITE_WAITED);
		wr(rsc.base + cbase + 4, addresses[r]);
		wr(rsc.base + cbase + 8, values[r]);
	}
	wr(rsc.base + RSC_TCS(tcs) + off_wait, mask);
	wr(rsc.base + RSC_TCS(tcs) + off_en, mask);
	settle();
	ctrl = rd(rsc.base + RSC_TCS(tcs) + off_ctrl) & ~(TCS_TRIGGER | TCS_ACTIVE_MODE);
	wr(rsc.base + RSC_TCS(tcs) + off_ctrl, ctrl | TCS_ACTIVE_MODE);
	wr(rsc.base + RSC_TCS(tcs) + off_ctrl, ctrl | TCS_ACTIVE_MODE | TCS_TRIGGER);
	began = now_us();
	while (now_us() - began < 100000) {
		done = rd(rsc.base + RSC_IRQ_STATUS) & (1u << tcs);
		if (done != 0 && rd(rsc.base + RSC_TCS(tcs) + off_stat) != 0) {
			break;
		}
		done = 0;
		sleep_us(25);
	}
	printf("adsp: %u: RPMh %s after %llu us; the commands' status %#x %#x, the TCS's %#x\n", step, done ? "HAS DONE IT" :
	    "HAS NOT SAID DONE", now_us() - began, rd(rsc.base + RSC_TCS(tcs) + off_cmd + 12),
	    rd(rsc.base + RSC_TCS(tcs) + off_cmd + stride + 12), rd(rsc.base + RSC_TCS(tcs) + off_stat));
	ctrl = rd(rsc.base + RSC_TCS(tcs) + off_ctrl);
	wr(rsc.base + RSC_TCS(tcs) + off_ctrl, ctrl & ~TCS_TRIGGER);
	wr(rsc.base + RSC_TCS(tcs) + off_ctrl, ctrl & ~(TCS_TRIGGER | TCS_ACTIVE_MODE));
	wr(rsc.base + RSC_TCS(tcs) + off_en, 0);
	wr(rsc.base + RSC_TCS(tcs) + off_wait, 0);
	wr(rsc.base + RSC_IRQ_CLEAR, 1u << tcs);
	wr(rsc.base + RSC_IRQ_ENABLE, irq_before);
	return done != 0;
}

'''
s = s[:si] + new_rails + s[ei:]

open(p, "w").write(s)
print("A2J_PATCH_OK")
PY
prc=$?
cat "$PATCHOUT" | tee -a "$LOG"
if [ $prc -ne 0 ] || ! grep -q A2J_PATCH_OK "$PATCHOUT"; then
  echo "ERROR: source patch failed" | tee -a "$LOG"; exit 1
fi
echo "=== patched rails() markers ===" | tee -a "$LOG"
grep -n "RSC major\|RSC_IRQ_ENABLE\|no idle TCS\|off_cmd" "$SRC" | tee -a "$LOG"

cd "$ROOT" || exit 1
./xnu-build.sh -j"$(nproc)" -k >> "$LOG" 2>&1
rc=$?
echo "BUILD_RC=$rc" | tee -a "$LOG"
grep -inE 'error:|fatal error|undefined symbol|ld: |cannot find' "$LOG" | head -80 | tee -a "$LOG"

K="$ROOT/xnu-src/xnu-8796.121.2/BUILD/obj/DEVELOPMENT_ARM64_BCM2837/mach.development.bcm2837"
if [ ! -f "$K" ]; then
  echo "ERROR: kernel not produced" | tee -a "$LOG"; exit 1
fi
cp -f "$K" "$OUT"
sha256sum "$OUT" | tee -a "$LOG"
strings "$OUT" | grep -i "81d00000\|9df00000\|RSC major\|no idle TCS" | head -10 | tee -a "$LOG"
NEW=$(strings "$OUT" | grep -c "81d00000\|9df00000")
echo "NEW_ADDR_STRINGS=$NEW" | tee -a "$LOG"
if [ "$NEW" -lt 2 ]; then
  echo "ERROR: patch did not reach compiled kernel" | tee -a "$LOG"; exit 1
fi
sha256sum "$ROOT/out/giulia-kernel/mach.ace5-public" | tee -a "$LOG"
echo "BUILD_DONE rc=$rc" | tee -a "$LOG"
exit 0
