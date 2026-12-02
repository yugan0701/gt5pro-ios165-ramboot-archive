#!/usr/bin/env python3
# Atomic clear+blit: append a full-panel clear command immediately before the
# layer's blit in the SAME command buffer / submit / fence. This removes the
# DPU-scan window between fb_clear and drawLayer that produced black flashes.
# New boot-arg fb_clear=3 enables it (1/2 remain the old separate-submit paths).
BASE = "/root/gt5pro-build/refs/HackiOS-Ace5/xnu-src/xnu-8796.121.2/iokit/Kernel/"
H = BASE + "RedwoodGPUDisplay.h"
C = BASE + "MiniIOMobileFramebuffer.cpp"

h = open(H, encoding="utf-8").read()
c = open(C, encoding="utf-8").read()
h0, c0 = h, c

# --- 1. displayBlit: add clearFirst parameter ---
h = h.replace(
    "static bool displayBlit(MiniIOSurface *source, MiniIOSurface *target, uint8_t *panel,\n"
    "    uint32_t width, uint32_t height, uint32_t stride, const int32_t *src, const int32_t *dst,\n"
    "    bool linear, uint32_t *completed)",
    "static bool displayBlit(MiniIOSurface *source, MiniIOSurface *target, uint8_t *panel,\n"
    "    uint32_t width, uint32_t height, uint32_t stride, const int32_t *src, const int32_t *dst,\n"
    "    bool linear, uint32_t *completed, bool clearFirst)", 1)
assert "bool clearFirst)" in h

# --- 2. emit clear commands before the blit, same buffer ---
needle = """        uint32_t *commands = (uint32_t *)gDisplayCommands->getBytesNoCopy();
        const int32_t solid[4] = {0, 0, 1, 1};
        uint32_t words = displayCommands(commands, from ? from->address : 0, to->address,
            source ? source->info.width : 1, source ? source->info.height : 1,
            source ? source->info.bytesPerRow : 64, stride, source ? src : solid, dst, linear, !source);
        redwood_gpu_to_memory(commands, words * 4);
"""
add = """        uint32_t *commands = (uint32_t *)gDisplayCommands->getBytesNoCopy();
        const int32_t solid[4] = {0, 0, 1, 1};
        uint32_t words = 0;
        if (clearFirst && source) {
            /* Full-panel clear as the first blit in this same buffer. The panel is then
             * covered by the layer's own blit before the fence is published, so the DPU
             * never scans a cleared-but-unpainted frame. */
            const int32_t all[4] = {0, 0, (int32_t)width, (int32_t)height};
            words = displayCommands(commands, 0, to->address, 1, 1, 64, stride,
                solid, all, false, true);
        }
        words += displayCommands(commands + words, from ? from->address : 0, to->address,
            source ? source->info.width : 1, source ? source->info.height : 1,
            source ? source->info.bytesPerRow : 64, stride, source ? src : solid, dst, linear, !source);
        redwood_gpu_to_memory(commands, words * 4);
"""
assert h.count(needle) == 1, ("commands anchor", h.count(needle))
h = h.replace(needle, add, 1)

# --- 3. RedwoodGPUDisplay() forwards clearFirst ---
h = h.replace(
    "RedwoodGPUDisplay(MiniIOSurface *source, const int32_t *src, const int32_t *dst,\n"
    "    uint8_t *panel, uint32_t width, uint32_t height, uint32_t stride, bool linear)\n"
    "{\n"
    "    return displayBlit(source, NULL, panel, width, height, stride, src, dst, linear, NULL);\n"
    "}",
    "RedwoodGPUDisplay(MiniIOSurface *source, const int32_t *src, const int32_t *dst,\n"
    "    uint8_t *panel, uint32_t width, uint32_t height, uint32_t stride, bool linear,\n"
    "    bool clearFirst)\n"
    "{\n"
    "    return displayBlit(source, NULL, panel, width, height, stride, src, dst, linear, NULL, clearFirst);\n"
    "}", 1)
assert "bool clearFirst)\n{\n    return displayBlit" in h

# --- 4. diagnostic caller passes false ---
h = h.replace(
    "    bool good = (!r->source || source) && target && displayBlit(source, target, NULL,\n"
    "        target->info.width, target->info.height, target->info.bytesPerRow, r->src, r->dst, r->linear, &r->fence);",
    "    bool good = (!r->source || source) && target && displayBlit(source, target, NULL,\n"
    "        target->info.width, target->info.height, target->info.bytesPerRow, r->src, r->dst, r->linear, &r->fence, false);", 1)
assert "&r->fence, false)" in h

# --- 5. MiniIOMobileFramebuffer: extern signature + drawLayer call + header no separate clear for fb_clear=3 ---
c = c.replace(
    "extern \"C\" bool RedwoodGPUDisplay(MiniIOSurface *, const int32_t *, const int32_t *,\n"
    "    uint8_t *, uint32_t, uint32_t, uint32_t, bool);",
    "extern \"C\" bool RedwoodGPUDisplay(MiniIOSurface *, const int32_t *, const int32_t *,\n"
    "    uint8_t *, uint32_t, uint32_t, uint32_t, bool, bool);", 1)
assert "bool, bool);" in c

# drawLayer: pass clearFirst when fb_clear>=3
needle_c = """		if (RedwoodGPUDisplay(s, source, destination, fBase, fPanelWidth, fPanelHeight, fRowBytes, filter)) {"""
add_c = """		if (RedwoodGPUDisplay(s, source, destination, fBase, fPanelWidth, fPanelHeight, fRowBytes, filter, gClearFrame >= 3)) {"""
assert c.count(needle_c) == 1, ("drawlayer call", c.count(needle_c))
c = c.replace(needle_c, add_c, 1)

# bottom-clear call site: extra false arg
c = c.replace(
    "if (!gGPUDisplay || !RedwoodGPUDisplay(NULL, NULL, dst, fBase, fPanelWidth, fPanelHeight, fRowBytes, false)) {",
    "if (!gGPUDisplay || !RedwoodGPUDisplay(NULL, NULL, dst, fBase, fPanelWidth, fPanelHeight, fRowBytes, false, false)) {", 1)
# show() independent clear call site
c = c.replace(
    "if (!gGPUDisplay || !RedwoodGPUDisplay(NULL, NULL, all, fBase, fPanelWidth, fPanelHeight, fRowBytes, false)) {",
    "if (!gGPUDisplay || !RedwoodGPUDisplay(NULL, NULL, all, fBase, fPanelWidth, fPanelHeight, fRowBytes, false, false)) {", 1)

# show() separate full clear: skip it when fb_clear>=3 (now folded into each blit)
needle_c2 = "	if (gClearFrame) {\n		int32_t all[4]"
add_c2 = "	if (gClearFrame && gClearFrame < 3) {\n		int32_t all[4]"
assert c.count(needle_c2) == 1, ("show clear guard", c.count(needle_c2))
c = c.replace(needle_c2, add_c2, 1)

# tunable comment
c = c.replace(
    " * Boot-arg fb_clear=2: clear only when a layer's identity or geometry changes.",
    " * Boot-arg fb_clear=2: clear only when a layer's identity or geometry changes.\n"
    " * Boot-arg fb_clear=3: atomic clear+blit in one submit (no black-flash window).", 1)

assert h != h0 and c != c0
open(H, "w", encoding="utf-8").write(h)
open(C, "w", encoding="utf-8").write(c)
print("PATCHED atomic clear+blit")
print("displayBlit clearFirst:", h.count("bool clearFirst)"))
print("drawLayer gClearFrame>=3:", c.count("gClearFrame >= 3"))
print("show guard <3:", c.count("gClearFrame < 3"))
print("extra-false call sites:", c.count("fRowBytes, false, false"))
