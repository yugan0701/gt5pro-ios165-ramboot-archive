#!/usr/bin/env python3
# Add fb_clear boot-arg: full panel clear before each composited frame.
# Also zero-initialize RowJob (K90 MISC-7 fix) to avoid stale stack fields.
import sys

P = "/root/gt5pro-build/refs/HackiOS-Ace5/xnu-src/xnu-8796.121.2/iokit/Kernel/MiniIOMobileFramebuffer.cpp"
s = open(P, encoding="utf-8").read()
orig = s

# 1. tunable right after gGPUDisplay declaration block
needle = 'static TUNABLE(uint32_t, gGPUDisplay, "fb_gpu", 0);\n'
add = needle + '''/*
 * Boot-arg fb_clear=1: clear the whole panel before drawing each frame's layers.
 * The framebuffer is persistent (cover-style composition): layers that shrink or
 * disappear leave their old pixels behind until something else covers them. A full
 * clear before compositing proves/removes that class of artifact at the cost of one
 * extra blit per frame.
 */
static TUNABLE(uint32_t, gClearFrame, "fb_clear", 0);
'''
assert s.count(needle) == 1, ("tunable anchor", s.count(needle))
s = s.replace(needle, add, 1)

# 2. RowJob zero-init (K90 MISC-7)
needle2 = "\tbool filter = gFilter != 0;\n\tRowJob job;\n"
add2 = "\tbool filter = gFilter != 0;\n\tRowJob job = {};\n"
assert s.count(needle2) == 1, ("rowjob anchor", s.count(needle2))
s = s.replace(needle2, add2, 1)

# 3. full clear at start of show(), right after `bool report;`
needle3 = "\tMiniIOSurface * recorded = NULL;\n\tbool report;\n"
add3 = '''\tMiniIOSurface * recorded = NULL;
	bool report;

	if (gClearFrame) {
		int32_t all[4] = {0, 0, (int32_t) fPanelWidth, (int32_t) fPanelHeight};
		if (!gGPUDisplay || !RedwoodGPUDisplay(NULL, NULL, all, fBase, fPanelWidth, fPanelHeight, fRowBytes, false)) {
			for (uint32_t y = 0; y < fPanelHeight; y++) {
				bzero(fBase + (size_t) y * fRowBytes, (size_t) fPanelWidth * 4);
			}
		}
	}
'''
assert s.count(needle3) == 1, ("show anchor", s.count(needle3))
s = s.replace(needle3, add3, 1)

assert s != orig
open(P, "w", encoding="utf-8").write(s)
print("PATCHED", P)
print("fb_clear anchor", s.count('"fb_clear"'), "rowjob", s.count("RowJob job = {}"), "clear", s.count("if (gClearFrame)"))
