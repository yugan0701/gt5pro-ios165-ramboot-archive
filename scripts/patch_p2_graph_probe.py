#!/usr/bin/env python3
"""P2: D320 I2S-sink AudioReach graph open/config/prepare/close (boot-arg graphp2=1).

Built on top of the already-proven P1 apps-SMMU takeover (boot-arg smmutakeover=1).

Meizu21 D320 is the reference: one sub-graph 0x4001, one generic container 0x5001
with ONLY the mandatory type property 0x0B001001, one I2S sink module 0x0700100A
as instance 0x6001, one input port / zero output ports, no connections. Then
SET_CFG (LPAIF type 0, interface 1, data line 1, 48 kHz/16 bit/stereo),
GRAPH_PREPARE, GRAPH_CLOSE and CLOSE_ALL.

P2 BOUNDARY: everything is INLINE in the GPR packet. No SHARED_MEM_MAP_REGIONS,
no AP buffer handed to the DSP, no WR_SH_MEM_EP data, no GRAPH_START (the step
that historically caused 900e). This is the safe "open the graph, no data" step.
"""
import sys
p = sys.argv[1]
s = open(p).read()

# 1. GPR GLINK channel (the same channel the APM_GET_SPF_STATE probe used).
old = "enum { CHANNEL_QRTR, CHANNEL_APR, CHANNEL_PMIC, CHANNELS };"
new = "enum { CHANNEL_QRTR, CHANNEL_APR, CHANNEL_PMIC, CHANNEL_GPR, CHANNELS };"
assert old in s, "channel enum not found"
s = s.replace(old, new, 1)

old = '\t\t[CHANNEL_PMIC] = { .name = "PMIC_RTR_ADSP_APPS", .ours = 3, .intents = { { 0x200, 6 }, { 0x1000, 2 }, { 0, 0 } } },\n'
new = old + '\t\t[CHANNEL_GPR] = { .name = "adsp_apps", .ours = 4, .intents = { { 0x800, 4 }, { 0x2000, 2 }, { 0, 0 } } },\n'
assert old in s, "channel table not found"
s = s.replace(old, new, 1)

old = "static void glink_reset(void);\n"
new = "static void glink_reset(void);\nstatic void p2_gpr_input(const void *, uint32_t);\n"
assert old in s, "glink_reset declaration not found"
s = s.replace(old, new, 1)

old = """\t\t\tif (from == CHANNEL_QRTR) {
\t\t\t\tqrtr_input(packet->data, packet->length);
\t\t\t} else if (from == CHANNEL_PMIC) {
\t\t\t\tbattmgr_input(packet->data, packet->length);
\t\t\t} else {
"""
new = """\t\t\tif (from == CHANNEL_QRTR) {
\t\t\t\tqrtr_input(packet->data, packet->length);
\t\t\t} else if (from == CHANNEL_PMIC) {
\t\t\t\tbattmgr_input(packet->data, packet->length);
\t\t\t} else if (from == CHANNEL_GPR) {
\t\t\t\tp2_gpr_input(packet->data, packet->length);
\t\t\t} else {
"""
assert old in s, "packet dispatch not found"
s = s.replace(old, new, 1)

marker = "/* ---- the steps, and their end ----------------------------------------------------------------------- */"
assert marker in s, "steps marker not found"

p2 = r'''/* ---- P2: Meizu21 D320 I2S-sink graph, open/config/prepare/close (boot-arg graphp2=1) ------------------ */
/* Same APM/GPR packet layout as the proven APM_GET_SPF_STATE probe. The graph is fully inline: we never
 * call SHARED_MEM_MAP_REGIONS and never give the DSP any of the P1 SMMU-mapped pages. Meizu21 needed 4
 * tries to learn that the container must carry ONLY the mandatory type property; the wrong 4-property
 * container creates a leaked container thread. Here we send the final D320 layout the first time, once. */
static volatile bool p2_status_seen;
static uint32_t p2_status_cmd, p2_status;

static void
p2_gpr_input(const void *data, uint32_t length)
{
	uint32_t words[8] = {};

	if (length > sizeof(words))
		length = (uint32_t)sizeof(words);
	memcpy(words, data, length);
	/* GPR_BASIC_RSP_RESULT = opcode 0x02001005, payload {command, status}. */
	if (length >= 32 && words[5] == 0x02001005u && words[6] == p2_status_cmd) {
		p2_status = words[7];
		__atomic_store_n(&p2_status_seen, true, __ATOMIC_RELEASE);
	}
	tell("adsp: p2: < GPR opcode %#x w0 %#x w1 %#x len %u\n", words[5], words[6], words[7], length);
}

static void
p2_put(uint8_t *p, uint32_t *n, uint32_t v)
{
	memcpy(p + *n, &v, 4);
	*n += 4;
}

static void
p2_pad8(uint8_t *p, uint32_t *n)
{
	while (*n & 7)
		p2_put(p, n, 0);
}

/* APPS port 1 -> APM instance 1, command header all zero. */
static void
p2_begin(uint8_t *p, uint32_t *n, uint32_t opcode)
{
	*n = 0;
	p2_put(p, n, 0);                        /* size, patched by p2_finish */
	p2_put(p, n, 2u | (3u << 8));           /* ADSP <- APPS */
	p2_put(p, n, 1); p2_put(p, n, 1);
	p2_put(p, n, 0x6d7a);
	p2_put(p, n, opcode);
	p2_put(p, n, 0); p2_put(p, n, 0); p2_put(p, n, 0); p2_put(p, n, 0);
}

static void
p2_finish(uint8_t *p, uint32_t n)
{
	uint32_t w0 = (6u << 4) | (n << 8), payload = n - 40;

	memcpy(p, &w0, 4);
	memcpy(p + 36, &payload, 4);
}

static void
p2_param(uint8_t *p, uint32_t *n, uint32_t inst, uint32_t id, uint32_t size)
{
	p2_put(p, n, inst); p2_put(p, n, id); p2_put(p, n, size); p2_put(p, n, 0);
}

static int
p2_send(uint8_t *p, uint32_t n, uint32_t cmd, const char *what)
{
	p2_status_cmd = cmd;
	p2_status = ~0u;
	__atomic_store_n(&p2_status_seen, false, __ATOMIC_RELEASE);
	if (glink_send(&glink.channel[CHANNEL_GPR], p, n) != 0) {
		tell("adsp: p2: %s -> NOT SENT\n", what);
		return -2;
	}
	for (unsigned ms = 0; ms < 5000 && !__atomic_load_n(&p2_status_seen, __ATOMIC_ACQUIRE); ms++)
		sleep_ms(1);
	{
		int st = __atomic_load_n(&p2_status_seen, __ATOMIC_ACQUIRE) ? (int)p2_status : -1;

		tell("adsp: p2: %s -> %d (0 = accepted)\n", what, st);
		return st;
	}
}

static int
p2_close_all(void)
{
	uint8_t p[128];
	uint32_t n;

	p2_begin(p, &n, 0x01001013);            /* APM_CMD_CLOSE_ALL */
	p2_finish(p, n);
	return p2_send(p, n, 0x01001013, "CLOSE_ALL");
}

static int
p2_simple(uint32_t opcode, uint32_t sg, const char *what)
{
	uint8_t p[128];
	uint32_t n;

	p2_begin(p, &n, opcode);
	p2_param(p, &n, 1, 0x08001005, 8);      /* APM_PARAM_ID_SUB_GRAPH_LIST */
	p2_put(p, &n, 1); p2_put(p, &n, sg);
	p2_pad8(p, &n);
	p2_finish(p, n);
	return p2_send(p, n, opcode, what);
}

static int
p2_graph_open(uint8_t *p, uint32_t *n)
{
	p2_begin(p, n, 0x01001000);             /* APM_CMD_GRAPH_OPEN */

	/* sub-graph 0x4001: low-latency (2), RX (2), playback (1). */
	p2_param(p, n, 1, 0x08001001, 48);
	p2_put(p, n, 1); p2_put(p, n, 0x4001); p2_put(p, n, 3);
	p2_put(p, n, 0x0800100E); p2_put(p, n, 4); p2_put(p, n, 2);
	p2_put(p, n, 0x0800100F); p2_put(p, n, 4); p2_put(p, n, 2);
	p2_put(p, n, 0x08001010); p2_put(p, n, 4); p2_put(p, n, 1);
	p2_pad8(p, n);
	/* container 0x5001: D320 says the type is the ONLY safe mandatory property. */
	p2_param(p, n, 1, 0x08001000, 32);
	p2_put(p, n, 1); p2_put(p, n, 0x5001); p2_put(p, n, 1);
	p2_put(p, n, 0x08001011); p2_put(p, n, 8); p2_put(p, n, 1); p2_put(p, n, 0x0B001001);
	p2_pad8(p, n);
	/* one I2S sink module 0x0700100A as instance 0x6001. */
	p2_param(p, n, 1, 0x08001002, 24);
	p2_put(p, n, 1); p2_put(p, n, 0x4001); p2_put(p, n, 0x5001);
	p2_put(p, n, 1); p2_put(p, n, 0x0700100A); p2_put(p, n, 0x6001);
	p2_pad8(p, n);
	/* module properties: 1 input port, 0 output ports. */
	p2_param(p, n, 1, 0x08001003, 32);
	p2_put(p, n, 1); p2_put(p, n, 0x6001); p2_put(p, n, 1);
	p2_put(p, n, 0x08001015); p2_put(p, n, 8); p2_put(p, n, 1); p2_put(p, n, 0);
	p2_pad8(p, n);
	/* no connections. */
	p2_finish(p, *n);
	return p2_send(p, *n, 0x01001000, "GRAPH_OPEN I2S sink");
}

static int
p2_graph_cfg(uint8_t *p, uint32_t *n)
{
	p2_begin(p, n, 0x01001006);             /* APM_CMD_SET_CFG */
	/* PARAM_ID_I2S_INTERFACE_CFG: LPAIF type 0, interface 1, data line 1, internal WS. */
	p2_param(p, n, 0x6001, 0x08001019, 16);
	p2_put(p, n, 0); p2_put(p, n, 1);
	p2_put(p, n, 1u | (1u << 16)); p2_put(p, n, 0);
	p2_pad8(p, n);
	/* PARAM_ID_MEDIA_FORMAT: 48 kHz, 16 bit, stereo, fixed point. */
	p2_param(p, n, 0x6001, 0x08001017, 16);
	p2_put(p, n, 48000);
	p2_put(p, n, 16u | (2u << 16));
	p2_put(p, n, 1);
	p2_pad8(p, n);
	/* PARAM_ID_FRAME_SIZE_FACTOR: 1. */
	p2_param(p, n, 0x6001, 0x08001018, 8);
	p2_put(p, n, 1);
	p2_pad8(p, n);
	p2_finish(p, *n);
	return p2_send(p, *n, 0x01001006, "SET_CFG I2S sink");
}

static void
p2_probe(void)
{
	uint32_t on = 0;
	uint8_t p[512];
	uint32_t n;
	int st;

	if (!PE_parse_boot_argn("graphp2", &on, sizeof(on)) || on != 1)
		return;
	tell("adsp: p2: === Meizu21 D320 graph: OPEN/SET_CFG/PREPARE/CLOSE, NO start, NO shared memory ===\n");
	for (unsigned ms = 0; ms < 5000 && !glink.channel[CHANNEL_GPR].open; ms++)
		sleep_ms(1);
	if (!glink.channel[CHANNEL_GPR].open) {
		tell("adsp: p2: the DSP did not open \"adsp_apps\"; no graph sent\n");
		return;
	}
	(void)p2_close_all();                   /* D315: start from a clean APM. */

	n = 0;
	st = p2_graph_open(p, &n);
	tell("adsp: p2: GRAPH_OPEN packet %u bytes\n", n);
	if (st != 0) {
		tell("adsp: p2: GRAPH_OPEN failed (%d); no cfg/prepare/start, closing\n", st);
		(void)p2_close_all();
		return;
	}
	st = p2_graph_cfg(p, &n);
	if (st == 0)
		st = p2_simple(0x01001001, 0x4001, "GRAPH_PREPARE");
	(void)p2_simple(0x01001004, 0x4001, "GRAPH_CLOSE");
	(void)p2_close_all();
	tell("adsp: p2: DONE (cfg/prepare last status %d); no START, no data, no DSP handoff\n", st);
}

'''
s = s.replace(marker, p2 + marker, 1)

old = "\t\tsmmu_takeover();                /* boot-arg smmutakeover=1: apps SMMU takeover for audio SIDs (P1) */\n"
new = old + "\t\tp2_probe();                     /* boot-arg graphp2=1: D320 I2S graph open/config/prepare/close (P2) */\n"
assert old in s, "call site not found"
s = s.replace(old, new, 1)

open(p, 'w').write(s)
print('P2_GRAPH_PROBE_PATCH_OK')
