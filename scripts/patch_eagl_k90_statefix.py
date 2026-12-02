#!/usr/bin/env python3
# Port three generic eagl state-machine fixes from Redmi K90 (SM8750/iOS26, k90-port)
# to this SM8650/iOS16.5 build. Only generic CoreAnimation/OSMesa mechanisms, no
# platform-specific code. Source: _ref_K90 docs/analysis/2026-11-09-implicit-state-machines.md
# SM-09 and SM-11. Backup was taken as eagl.c.bak.pre-k90-statefix.
import sys

P = "/root/gt5pro-build/refs/HackiOS-Ace5/userland/src/eagl.c"
s = open(P, encoding="utf-8").read()
orig = s

# --- Fix 1 (SM-09): clear_now() must save/restore color+depth write masks. ---
old1 = """static void
clear_now(struct eagl *e)
{
\tGLint box[4] = { 0, 0, 0, 0 };
\tGLfloat colour[4] = { 0, 0, 0, 0 };
\tGLboolean boxed;

\tif (e->unclear == 0) {
\t\treturn;
\t}
\tboxed = glIsEnabled(GL_SCISSOR_TEST);
\tglGetIntegerv(GL_SCISSOR_BOX, box);
\tglGetFloatv(GL_COLOR_CLEAR_VALUE, colour);
\t(e->unclear_boxed ? glEnable : glDisable)(GL_SCISSOR_TEST);"""
new1 = """static void
clear_now(struct eagl *e)
{
\tGLint box[4] = { 0, 0, 0, 0 };
\tGLfloat colour[4] = { 0, 0, 0, 0 };
\tGLboolean color_mask[4] = { GL_TRUE, GL_TRUE, GL_TRUE, GL_TRUE };
\tGLboolean depth_mask = GL_TRUE;
\tGLboolean boxed;

\tif (e->unclear == 0) {
\t\treturn;
\t}
\tboxed = glIsEnabled(GL_SCISSOR_TEST);
\tglGetIntegerv(GL_SCISSOR_BOX, box);
\tglGetFloatv(GL_COLOR_CLEAR_VALUE, colour);
\tglGetBooleanv(GL_COLOR_WRITEMASK, color_mask);
\tglGetBooleanv(GL_DEPTH_WRITEMASK, &depth_mask);
\tglColorMask(GL_TRUE, GL_TRUE, GL_TRUE, GL_TRUE);
\tglDepthMask(GL_TRUE);
\t(e->unclear_boxed ? glEnable : glDisable)(GL_SCISSOR_TEST);"""
assert s.count(old1) == 1, f"fix1 anchor count={s.count(old1)}"
s = s.replace(old1, new1)

old1b = """\tglClear(e->unclear);
\te->unclear = 0;
\t(boxed ? glEnable : glDisable)(GL_SCISSOR_TEST);
\tglScissor(box[0], box[1], box[2], box[3]);
\tglClearColor(colour[0], colour[1], colour[2], colour[3]);
}"""
new1b = """\tglClear(e->unclear);
\te->unclear = 0;
\tglColorMask(color_mask[0], color_mask[1], color_mask[2], color_mask[3]);
\tglDepthMask(depth_mask);
\t(boxed ? glEnable : glDisable)(GL_SCISSOR_TEST);
\tglScissor(box[0], box[1], box[2], box[3]);
\tglClearColor(colour[0], colour[1], colour[2], colour[3]);
}"""
assert s.count(old1b) == 1, f"fix1b anchor count={s.count(old1b)}"
s = s.replace(old1b, new1b)

# GL enums: K90 defines them explicitly. Check ours does not already.
if "#define GL_DEPTH_WRITEMASK" not in s:
    # insert near other GL defines
    marker = "#define GL_SCISSOR_TEST                 0x0c11\n"
    assert s.count(marker) == 1, "enum marker"
    s = s.replace(marker, marker + "#define GL_DEPTH_WRITEMASK              0x0b72\n#define GL_COLOR_WRITEMASK              0x0c23\n")

# --- Fix 2 (SM-11): drawing() must invalidate blur chains built from the picture being drawn into. ---
old2 = """\tframe_begin(e);
\tif (e->framebuffer != 0 && e->colour != 0 && (image = image_of(e, e->colour)) != NULL && image->target) {
\t\timage->drawn = image->painted = true;"""
new2 = """\tframe_begin(e);
\tif (e->framebuffer != 0 && e->colour != 0) {
\t\tfor (unsigned i = 0; i < VBLUR_CHAINS; i++) {
\t\t\tif (e->chains[i].picture == e->colour) {
\t\t\t\te->chains[i].made = 0;
\t\t\t}
\t\t}
\t}
\tif (e->framebuffer != 0 && e->colour != 0 && (image = image_of(e, e->colour)) != NULL && image->target) {
\t\timage->drawn = image->painted = true;"""
assert s.count(old2) == 1, f"fix2 anchor count={s.count(old2)}"
s = s.replace(old2, new2)

# --- Fix 3 (SM-09): flush pending clear before a group's content is read. ---
old3 = """\tif (colours == NULL || !group_programs(e)) {
\t\t/* not one of ours: what it reads is what CoreAnimation drew, and what it draws into is no longer a
\t\t * vibrant layer's coverage, nor empty */
\t\tfor (unsigned unit = 0; unit < 4 && e->groups != NULL; unit++) {"""
new3 = """\tif (colours == NULL || !group_programs(e)) {
\t\t/* not one of ours: what it reads is what CoreAnimation drew, and what it draws into is no longer a
\t\t * vibrant layer's coverage, nor empty */
\t\tclear_now(e);
\t\tfor (unsigned unit = 0; unit < 4 && e->groups != NULL; unit++) {"""
assert s.count(old3) == 1, f"fix3 anchor count={s.count(old3)}"
s = s.replace(old3, new3)

assert s != orig, "no change"
open(P, "w", encoding="utf-8").write(s)
print("PATCH_OK")
print("delta_bytes", len(s) - len(orig))
