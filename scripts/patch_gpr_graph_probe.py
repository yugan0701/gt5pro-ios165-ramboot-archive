#!/usr/bin/env python3
"""Add a one-shot, read-only AudioReach GRAPH_OPEN probe (boot-arg gpr=2)."""
import sys
p = sys.argv[1]
s = open(p).read()
if 'gpr_graph_open_probe' in s:
    print('GPR_GRAPH_ALREADY_PATCHED')
    raise SystemExit(0)

old = "static volatile bool gpr_seen;\nstatic uint32_t gpr_opcode, gpr_word0, gpr_word1;\n"
new = old + "static volatile bool gpr_status_seen;\nstatic uint32_t gpr_status_cmd;\nstatic int gpr_status;\n"
assert old in s
s = s.replace(old, new, 1)

old = """\tgpr_opcode = words[5];
\tgpr_word0 = length >= 28 ? words[6] : 0;
\tgpr_word1 = length >= 32 ? words[7] : 0;
\t__atomic_store_n(&gpr_seen, true, __ATOMIC_RELEASE);
"""
new = """\tgpr_opcode = words[5];
\tgpr_word0 = length >= 28 ? words[6] : 0;
\tgpr_word1 = length >= 32 ? words[7] : 0;
\tif (gpr_opcode == 0x02001005 && gpr_word0 == gpr_status_cmd) {
\t\tgpr_status = (int)gpr_word1;
\t\t__atomic_store_n(&gpr_status_seen, true, __ATOMIC_RELEASE);
\t}
\t__atomic_store_n(&gpr_seen, true, __ATOMIC_RELEASE);
"""
assert old in s
s = s.replace(old, new, 1)

helpers = r'''/* ---- AudioReach GRAPH_OPEN probe (boot-arg gpr=2) --------------------------------------------------- */
/* One generic-container graph with the I2S sink module from the Meizu21 bring-up. It opens and closes
 * immediately, with no shared memory and no audio data: it only tells us whether GT5 Pro's SPF accepts
 * the APM command layer before we spend time on a WSA884x SoundWire sink graph. */
static void
gpr_put(uint8_t *p, uint32_t *n, uint32_t v)
{
	memcpy(p + *n, &v, 4);
	*n += 4;
}

static void
gpr_pad8(uint8_t *p, uint32_t *n)
{
	while (*n & 7)
		gpr_put(p, n, 0);
}

static void
gpr_begin(uint8_t *p, uint32_t *n, uint32_t src, uint32_t dst, uint32_t opcode)
{
	*n = 0;
	gpr_put(p, n, 0);                       /* size, patched by gpr_finish */
	gpr_put(p, n, 2u | (3u << 8));          /* ADSP <- APPS */
	gpr_put(p, n, src);
	gpr_put(p, n, dst);
	gpr_put(p, n, 0x6d7a);
	gpr_put(p, n, opcode);
	gpr_put(p, n, 0);                       /* common command header */
	gpr_put(p, n, 0);
	gpr_put(p, n, 0);
	gpr_put(p, n, 0);
}

static void
gpr_finish(uint8_t *p, uint32_t n)
{
	uint32_t w0 = (6u << 4) | (n << 8), payload = n - 40;
	memcpy(p, &w0, 4);
	memcpy(p + 36, &payload, 4);
}

static void
gpr_param(uint8_t *p, uint32_t *n, uint32_t inst, uint32_t id, uint32_t size)
{
	gpr_put(p, n, inst);
	gpr_put(p, n, id);
	gpr_put(p, n, size);
	gpr_put(p, n, 0);
}

static int
gpr_send_cmd(uint8_t *p, uint32_t n, uint32_t cmd)
{
	gpr_status_cmd = cmd;
	gpr_status = -1;
	__atomic_store_n(&gpr_status_seen, false, __ATOMIC_RELEASE);
	if (glink_send(&glink.channel[CHANNEL_GPR], p, n) != 0)
		return -2;
	for (unsigned ms = 0; ms < 3000 && !__atomic_load_n(&gpr_status_seen, __ATOMIC_ACQUIRE); ms++)
		sleep_ms(1);
	return __atomic_load_n(&gpr_status_seen, __ATOMIC_ACQUIRE) ? gpr_status : -1;
}

static void
gpr_graph_open_probe(void)
{
	uint8_t p[256];
	uint32_t n = 0;
	int st;

	tell("adsp: gpr: graph probe: GRAPH_OPEN one I2S sink module 0x0700100A (no data)\n");
	gpr_begin(p, &n, 1, 1, 0x01001000);
	gpr_param(p, &n, 1, 0x08001001, 48);
	gpr_put(p, &n, 1); gpr_put(p, &n, 0x4001); gpr_put(p, &n, 3);
	gpr_put(p, &n, 0x0800100E); gpr_put(p, &n, 4); gpr_put(p, &n, 2);
	gpr_put(p, &n, 0x0800100F); gpr_put(p, &n, 4); gpr_put(p, &n, 2);
	gpr_put(p, &n, 0x08001010); gpr_put(p, &n, 4); gpr_put(p, &n, 1);
	gpr_pad8(p, &n);
	gpr_param(p, &n, 1, 0x08001000, 64);
	gpr_put(p, &n, 1); gpr_put(p, &n, 0x5001); gpr_put(p, &n, 4);
	gpr_put(p, &n, 0x08001011); gpr_put(p, &n, 8); gpr_put(p, &n, 1); gpr_put(p, &n, 0x0B001001);
	gpr_put(p, &n, 0x08001012); gpr_put(p, &n, 4); gpr_put(p, &n, 4);
	gpr_put(p, &n, 0x08001013); gpr_put(p, &n, 4); gpr_put(p, &n, 8192);
	gpr_put(p, &n, 0x08001014); gpr_put(p, &n, 4); gpr_put(p, &n, 2);
	gpr_pad8(p, &n);
	gpr_param(p, &n, 1, 0x08001002, 24);
	gpr_put(p, &n, 1); gpr_put(p, &n, 0x4001); gpr_put(p, &n, 0x5001);
	gpr_put(p, &n, 1); gpr_put(p, &n, 0x0700100A); gpr_put(p, &n, 0x6001);
	gpr_pad8(p, &n);
	gpr_param(p, &n, 1, 0x08001003, 32);
	gpr_put(p, &n, 1); gpr_put(p, &n, 0x6001); gpr_put(p, &n, 1);
	gpr_put(p, &n, 0x08001015); gpr_put(p, &n, 8); gpr_put(p, &n, 1); gpr_put(p, &n, 0);
	gpr_pad8(p, &n);
	gpr_param(p, &n, 1, 0x08001004, 8);
	gpr_put(p, &n, 0);
	gpr_pad8(p, &n);
	gpr_finish(p, n);
	st = gpr_send_cmd(p, n, 0x01001000);
	tell("adsp: gpr: GRAPH_OPEN I2S sink -> %d (0 = accepted)\n", st);

	n = 0;
	gpr_begin(p, &n, 1, 1, 0x01001013);
	gpr_finish(p, n);
	st = gpr_send_cmd(p, n, 0x01001013);
	tell("adsp: gpr: CLOSE_ALL after graph probe -> %d\n", st);
}

'''
marker = "static bool\ngpr_probe(void)\n{"
assert marker in s
s = s.replace(marker, helpers + marker, 1)

old = "\tif (!PE_parse_boot_argn(\"gpr\", &on, sizeof(on)) || on != 1)\n"
new = "\tif (!PE_parse_boot_argn(\"gpr\", &on, sizeof(on)) || (on != 1 && on != 2))\n"
assert old in s
s = s.replace(old, new, 1)

old = """\ttell("adsp: gpr: APM_GET_SPF_STATE rsp opcode %#x, SPF state %u (1 = ready)\\n", gpr_opcode, gpr_word0);
\treturn gpr_opcode == 0x02001007 && gpr_word0 == 1;
"""
new = """\ttell("adsp: gpr: APM_GET_SPF_STATE rsp opcode %#x, SPF state %u (1 = ready)\\n", gpr_opcode, gpr_word0);
\tif (on == 2)
\t\tgpr_graph_open_probe();
\treturn gpr_opcode == 0x02001007 && gpr_word0 == 1;
"""
assert old in s
s = s.replace(old, new, 1)

open(p, 'w').write(s)
print('GPR_GRAPH_PATCH_OK')
