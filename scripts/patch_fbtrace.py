#!/usr/bin/env python3
# Add fb_trace=N boot-arg: log the first N swaps' layer set/cleared/surface/dst
# (default 8 = current behaviour). fb_trace=100000 logs the whole run so we can
# see exactly what the compositor submits when the tearing is on screen.
P = "/root/gt5pro-build/refs/HackiOS-Ace5/xnu-src/xnu-8796.121.2/iokit/Kernel/MiniIOMobileFramebuffer.cpp"
s = open(P, encoding="utf-8").read()
orig = s

needle = 'static TUNABLE(uint32_t, gGPUDisplay, "fb_gpu", 0);\n'
add = needle + '''/* Boot-arg fb_trace=N: report the first N swaps' layer geometry (default 8). */
static TUNABLE(uint32_t, gTraceSwaps, "fb_trace", 8);
'''
assert s.count(needle) == 1
s = s.replace(needle, add, 1)

needle2 = "\treport = fSwapsShown < 8;\n"
add2 = "\treport = fSwapsShown < gTraceSwaps;\n"
assert s.count(needle2) == 1, ("report gate", s.count(needle2))
s = s.replace(needle2, add2, 1)

# Also log the dst rect for each layer when reporting (currently only in the report branch)
needle3 = """		if (report) {
			IOLog("MiniIOMobileFramebuffer: swap %u layer %u: surface %u%s (%ux%u '%c%c%c%c') "
			    "from %d,%d %dx%d to %d,%d %dx%d, layers set 0x%x\\n", swapWord(swap, SWAP_ID), layer, sid,
			    s ? "" : " MISSING", s ? s->info.width : 0, s ? s->info.height : 0,
			    s ? (int) (s->info.pixelFormat >> 24 & 0xff) : '?', s ? (int) (s->info.pixelFormat >> 16 & 0xff) : '?',
			    s ? (int) (s->info.pixelFormat >> 8 & 0xff) : '?', s ? (int) (s->info.pixelFormat & 0xff) : '?',
			    src[0], src[1], src[2], src[3], dst[0], dst[1], dst[2], dst[3], set);
		}
"""
# keep as is - the existing report already logs geometry per layer. Nothing to change.
assert s.count(needle3) == 1, ("report body", s.count(needle3))

assert s != orig
open(P, "w", encoding="utf-8").write(s)
print("PATCHED fb_trace")
print("gTraceSwaps", s.count("gTraceSwaps"), "gate", s.count("fSwapsShown < gTraceSwaps"))
