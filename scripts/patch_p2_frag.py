#!/usr/bin/env python3
"""P2: send >128-byte GPR packets as GLINK fragments (the DSP only offers 128-byte intents)."""
import sys
p = sys.argv[1]
s = open(p).read()

marker = "static int\np2_send(uint8_t *p, uint32_t n, uint32_t cmd, const char *what)\n{"
assert marker in s, "p2_send not found"

frag = r'''/* The DSP's "adsp_apps" channel offers only 128-byte intents; the D320 GRAPH_OPEN packet is
 * 240 bytes. Linux/Meizu21 GLINK carries this as two DATA fragments: each fragment carries the
 * same intent id, "size" is the bytes in this fragment, and "left" is the bytes still to come.
 * The receiver assembles them into the intent before handing the whole GPR packet to the APM. */
static int
p2_glink_send_frag(const void *data, uint32_t length, uint32_t chunk)
{
	struct glink_channel *gc = &glink.channel[CHANNEL_GPR];
	struct {
		struct glink_message message;
		uint32_t size, left;
	} header;
	int found = -1;
	uint32_t off;

	if (!glink.up || !gc->open || glink.broken)
		return ENOTCONN;
	lck_mtx_lock(&glink_lock);
	glink_pump();
	if (!glink.up || !gc->open || glink.broken) {
		lck_mtx_unlock(&glink_lock);
		return ENOTCONN;
	}
	for (unsigned n = 0; n < sizeof(gc->their_intents) / sizeof(gc->their_intents[0]); n++) {
		if (gc->their_intents[n].there && !gc->their_intents[n].in_use &&
		    gc->their_intents[n].size >= chunk) { found = (int)n; break; }
	}
	if (found < 0) {
		lck_mtx_unlock(&glink_lock);
		return ENOBUFS;
	}
	gc->their_intents[found].in_use = true;
	header.message.command = GLINK_DATA;
	header.message.param1 = (uint16_t)gc->ours;
	header.message.param2 = gc->their_intents[found].id;
	for (off = 0; off < length; off += chunk) {
		uint32_t n = length - off < chunk ? length - off : chunk;

		header.size = n;
		header.left = length - off - n;
		glink_put(&header, sizeof(header), (const uint8_t *)data + off, n);
	}
	lck_mtx_unlock(&glink_lock);
	tell("adsp: p2: GLINK %u bytes in %u-byte fragments on intent %u\n", length, chunk,
	    gc->their_intents[found].id);
	return 0;
}

'''
s = s.replace(marker, frag + marker, 1)

old = "\t\tint e = glink_send(&glink.channel[CHANNEL_GPR], p, n);\n"
new = "\t\tint e = n > 128 ? p2_glink_send_frag(p, n, 128) : glink_send(&glink.channel[CHANNEL_GPR], p, n);\n"
assert old in s, "send call not found"
s = s.replace(old, new, 1)

open(p, 'w').write(s)
print('P2_FRAG_PATCH_OK')
