#!/usr/bin/env python3
"""Add a minimal GPR/AudioReach probe (boot-arg gpr=1) to redwood_adsp.c."""
import sys
p = sys.argv[1]
s = open(p).read()

old = "enum { CHANNEL_QRTR, CHANNEL_APR, CHANNEL_PMIC, CHANNELS };"
new = "enum { CHANNEL_QRTR, CHANNEL_APR, CHANNEL_PMIC, CHANNEL_GPR, CHANNELS };"
assert old in s
s = s.replace(old, new, 1)

old = '\t\t[CHANNEL_PMIC] = { .name = "PMIC_RTR_ADSP_APPS", .ours = 3, .intents = { { 0x200, 6 }, { 0x1000, 2 }, { 0, 0 } } },\n'
new = old + '\t\t[CHANNEL_GPR] = { .name = "adsp_apps", .ours = 4, .intents = { { 0x800, 4 }, { 0x2000, 2 }, { 0, 0 } } },\n'
assert old in s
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
\t\t\t\tgpr_input(packet->data, packet->length);
\t\t\t} else {
"""
assert old in s
s = s.replace(old, new, 1)

marker = "/* ---- the steps, and their end ----------------------------------------------------------------------- */"
assert marker in s
gpr = r'''/* ---- GPR/AudioReach: minimal APM probe (boot-arg gpr=1) --------------------------------------------- */
/* The GLINK channel "adsp_apps" carries Qualcomm GPR packets. Meizu21 (same SM8650) proved that the
 * APM answers APM_CMD_GET_SPF_STATE on it. This is only a read-only bring-up check: no graph is opened
 * and no shared memory is handed to the DSP, so it cannot hang the phone like the audio experiments. */
static volatile bool gpr_seen;
static uint32_t gpr_opcode, gpr_word0, gpr_word1;
static uint8_t gpr_last[128];
static uint32_t gpr_last_len;

static void
gpr_input(const void *data, uint32_t length)
{
	uint32_t words[8] = {};
	if (length > sizeof(words))
		length = (uint32_t)sizeof(words);
	memcpy(words, data, length);
	gpr_last_len = length;
	memcpy(gpr_last, data, length);
	gpr_opcode = words[5];
	gpr_word0 = length >= 28 ? words[6] : 0;
	gpr_word1 = length >= 32 ? words[7] : 0;
	__atomic_store_n(&gpr_seen, true, __ATOMIC_RELEASE);
	tell("adsp: gpr: < opcode %#x len %u w0 %#x w1 %#x\n", gpr_opcode, length, gpr_word0, gpr_word1);
}

static bool
gpr_probe(void)
{
	uint32_t on = 0, words[10] = {};
	uint8_t packet[40];

	if (!PE_parse_boot_argn("gpr", &on, sizeof(on)) || on != 1)
		return false;
	for (unsigned ms = 0; ms < 5000 && !glink.channel[CHANNEL_GPR].open; ms++)
		sleep_ms(1);
	if (!glink.channel[CHANNEL_GPR].open) {
		tell("adsp: gpr: the DSP did not open \"adsp_apps\"\n");
		return false;
	}
	/* GPR header: size, domains APPS(3)->ADSP(2), ports, marker, opcode;
	 * followed by an all-zero common command header and a zero payload size. */
	words[0] = (6u << 4) | ((uint32_t)sizeof(packet) << 8);
	words[1] = 2u | (3u << 8);
	words[2] = 1; words[3] = 1; words[4] = 0x6d7a;
	words[5] = 0x01001021;                  /* APM_CMD_GET_SPF_STATE */
	memcpy(packet, words, sizeof(packet));
	__atomic_store_n(&gpr_seen, false, __ATOMIC_RELEASE);
	if (glink_send(&glink.channel[CHANNEL_GPR], packet, sizeof(packet)) != 0) {
		tell("adsp: gpr: failed to send APM_CMD_GET_SPF_STATE\n");
		return false;
	}
	for (unsigned ms = 0; ms < 3000 && !__atomic_load_n(&gpr_seen, __ATOMIC_ACQUIRE); ms++)
		sleep_ms(1);
	if (!__atomic_load_n(&gpr_seen, __ATOMIC_ACQUIRE)) {
		tell("adsp: gpr: no answer to APM_CMD_GET_SPF_STATE\n");
		return false;
	}
	tell("adsp: gpr: APM_GET_SPF_STATE rsp opcode %#x, SPF state %u (1 = ready)\n", gpr_opcode, gpr_word0);
	return gpr_opcode == 0x02001007 && gpr_word0 == 1;
}

'''
s = s.replace(marker, gpr + marker, 1)

old = "\t\tbattmgr_start();                /* (how the battery is, from the DSP; battmgr=0: not asked) */\n"
new = old + "\t\tgpr_probe();                    /* (boot-arg gpr=1: read-only AudioReach/APM probe) */\n"
assert old in s
s = s.replace(old, new, 1)

open(p, 'w').write(s)
print('GPR_PROBE_PATCH_OK')
