#!/usr/bin/env python3
# A4: port the Meizu21 DTB-PAS battery bring-up onto GT5 Pro's redwood_adsp.c.
# Starts from the clean A3 source (before throwaway diagnostics).
import re, shutil, sys

SRC = "/root/gt5pro-build/refs/HackiOS-Ace5/xnu-src/xnu-8796.121.2/bsd/dev/redwood_adsp.c"
CLEAN = SRC + ".pre-a3diag.1796166289"

s = open(CLEAN, encoding="utf-8").read()

def sub(pattern, repl, name, count=1):
    global s
    s2, n = re.subn(pattern, repl, s, count=count, flags=re.S)
    if n != count:
        print("FAILED", name, "matches", n)
        sys.exit(1)
    s = s2
    print("OK", name)

# 1. Constants and parameterised firmware globals.
sub(
    r"#define ADSP_MEMORY             0x9df00000u[^\n]*\n#define ADSP_MEMORY_SIZE        0x05280000u\n#define PAS_ADSP                1[^\n]*\n",
    """#define ADSP_MEMORY             0x9df00000u     /* dt: reserved-memory adsp@86700000, memory-region of qcom,lpass@3700000 */
#define ADSP_MEMORY_SIZE        0x05280000u
#define PAS_ADSP                1               /* dt: qcom,pas-id */

/* GT5 Pro vendor_boot_a.dtb: q6_adsp_dtb_region@a0600000 has reg 0xa2600000 0x80000.
 * Meizu 21 uses 0x9de80000; that address is not reserved on this phone. */
#define DTB_MEMORY              0xa2600000u
#define DTB_MEMORY_SIZE         0x80000u
#define PAS_DTB                 36

static uint32_t fw_base = ADSP_MEMORY;
static uint32_t fw_size = ADSP_MEMORY_SIZE;
static uint32_t fw_pas = PAS_ADSP;
static const char *fw_mdt = "adsp.mdt";
static const char *fw_fmt = "adsp.b%02u";
static bool fw_split_hash = false;

static void
fw_adsp_defaults(void)
{
\tfw_base = ADSP_MEMORY;
\tfw_size = ADSP_MEMORY_SIZE;
\tfw_pas = PAS_ADSP;
\tfw_mdt = "adsp.mdt";
\tfw_fmt = "adsp.b%02u";
\tfw_split_hash = false;
}
""",
    "constants",
)

# 2. TrustZone calls: resume SCM_INTERRUPTED and retry EBUSY, like Meizu21AdspTransport.cpp.
sub(
    r"static int32_t\nscm\(const char \*what, uint64_t function, uint64_t arguments, uint64_t first, uint64_t second, uint64_t third, uint64_t \*answer\)\n\{.*?\n\}\n\nstatic uint32_t\nour_item_find",
    r"""static int32_t
scm(const char *what, uint64_t function, uint64_t arguments, uint64_t first, uint64_t second, uint64_t third, uint64_t *answer)
{
\tuint64_t session = 0;
\tint32_t result = -1;

\tfunction |= SCM_64 | SCM_SIP;
\ttell("adsp: %u: about to ask TrustZone %s: smc %#llx, arguments %#llx, %#llx, %#llx\n", step, what, function, first,
\t    second, third);
\tsnprintf(last_write, sizeof(last_write), "step %u asked TrustZone %#llx(%#llx, %#llx)", step, function, first, second);
\t/* A4: the secure world may answer INTERRUPTED (resume in its session) or EBUSY (-12). */
\tfor (unsigned busy = 0; busy < 20; busy++) {
\t\tsession = 0;
\t\tfor (int i = 0; i < 256; i++) {
\t\t\tregister uint64_t x0 __asm__("x0") = i == 0 ? function : SCM_INTERRUPTED;
\t\t\tregister uint64_t x1 __asm__("x1") = arguments;
\t\t\tregister uint64_t x2 __asm__("x2") = first;
\t\t\tregister uint64_t x3 __asm__("x3") = second;
\t\t\tregister uint64_t x4 __asm__("x4") = third;
\t\t\tregister uint64_t x5 __asm__("x5") = 0;
\t\t\tregister uint64_t x6 __asm__("x6") = session;
\t\t\tregister uint64_t x7 __asm__("x7") = 0;

\t\t\t__asm__ volatile ("smc #0" : "+r" (x0), "+r" (x1), "+r" (x2), "+r" (x3), "+r" (x4), "+r" (x5), "+r" (x6),
\t\t\t    "+r" (x7) : : "x8", "x9", "x10", "x11", "x12", "x13", "x14", "x15", "x16", "x17", "memory");
\t\t\tsession = x6;
\t\t\tif (x0 != SCM_INTERRUPTED) {
\t\t\t\tresult = (int32_t)x0;
\t\t\t\t*answer = x1;
\t\t\t\tbreak;
\t\t\t}
\t\t}
\t\tif (result != -12) { /* QCOM_SCM_V2_EBUSY */
\t\t\ttell("adsp: %u: TrustZone returns %d, answer %#llx\n", step, result, *answer);
\t\t\treturn result;
\t\t}
\t\tresult = -1;
\t\tsleep_us(30000);
\t}
\ttell("adsp: %u: TrustZone keeps saying the call was interrupted or busy\n", step);
\treturn -1;
}

static uint32_t
our_item_find""",
    "scm retries",
)

# 3. rail_position: remember the highest available level for a max-level vote.
sub(
    r"\t\t\tprintf\(\"adsp: %u: RPMh has %s\\n\", step, levels\);\n\t\t\tfor \(unsigned l = 0; l < entry\[i\]\.length / 2u && l < 16; l\+\+\) \{\n\t\t\t\tif \(\(uint32_t\)\(data\[2 \* l\] \| data\[2 \* l \+ 1\] << 8\) >= level\) \{\n\t\t\t\t\t\*address = entry\[i\]\.address;\n\t\t\t\t\treturn \(int\)l;\n\t\t\t\t\}\n\t\t\t\}\n\t\t\treturn -1;",
    r"""\t\t\tprintf("adsp: %u: RPMh has %s\n", step, levels);
\t\t\tint last = -1;
\t\t\tfor (unsigned l = 0; l < entry[i].length / 2u && l < 16; l++) {
\t\t\t\tuint32_t value = data[2 * l] | data[2 * l + 1] << 8;
\t\t\t\tif (value >= level) {
\t\t\t\t\t*address = entry[i].address;
\t\t\t\t\treturn (int)l;
\t\t\t\t}
\t\t\t\tlast = (int)l;
\t\t\t}
\t\t\treturn level >= 0xffffu ? last : -1;""",
    "rail_position max",
)

# 4. rails(): add XO and vote all three rails.
sub(
    r'\tstatic const char \*const names\[2\] = \{ "lcx\.lvl", "lmx\.lvl" \};\n\tuint32_t addresses\[2\] = \{ 0, 0 \}, values\[2\] = \{ 0, 0 \}, done = 0, mask, tcs = 0;',
    '\tstatic const char *const names[3] = { "lcx.lvl", "lmx.lvl", "xo.lvl" };\n\tuint32_t addresses[3] = { 0, 0, 0 }, values[3] = { 0, 0, 0 }, done = 0, mask, tcs = 0;',
    "rails arrays",
)
sub(
    r"\tfor \(unsigned r = 0; r < 2; r\+\+\) \{\n\t\tint position = level == 0 \? 0 : rail_position\(names\[r\], level, &addresses\[r\]\);\n\n\t\tif \(level == 0\) \{\n\t\t\trail_position\(names\[r\], 0, &addresses\[r\]\);\n\t\t\}\n\t\tif \(position < 0 \|\| addresses\[r\] == 0\) \{",
    r"""\tfor (unsigned r = 0; r < 3; r++) {
\t\tint position;
\t\tif (r == 2) {
\t\t\t/* Stock pineapple XO ARC has offset 0 and on value 3, not an aux index. */
\t\t\tposition = rail_position(names[r], 0, &addresses[r]);
\t\t\tvalues[r] = level == 0 ? 0u : 3u;
\t\t} else {
\t\t\tposition = level == 0 ? 0 : rail_position(names[r], level, &addresses[r]);
\t\t\tif (level == 0) {
\t\t\t\trail_position(names[r], 0, &addresses[r]);
\t\t\t}
\t\t\tvalues[r] = (uint32_t)position;
\t\t}
\t\tif (position < 0 || addresses[r] == 0) {""",
    "rails resources",
)
sub(r"\tmask = \(1u << 2\) - 1u;", r"\tmask = (1u << 3) - 1u;", "rails mask")
s2, n = re.subn(r"\tfor \(unsigned r = 0; r < 2; r\+\+\) \{\n\t\tuint32_t cbase", "\tfor (unsigned r = 0; r < 3; r++) {\n\t\tuint32_t cbase", s)
if n != 1:
    print("FAILED rails write loop", n); sys.exit(1)
s = s2
print("OK rails write loop")

# 5. Parameterised image loader: place segments relative to the image's lowest address.
sub(
    r"static bool\nstep_firmware\(void\)\n\{.*?\n\}\n\n/\* ---- step 3",
    r"""static bool
step_firmware(void)
{
\tstruct elf_segment segment;
\tconst uint8_t *header;
\tuint64_t size = 0, files = 0;
\tuint32_t count, hashes = 0, lowest = ~0u, highest = 0;

\tannounce("find the DSP image in the small image or on the root, and check it against its own header");
\timage_forget();
\timage.segments = 0;
\theader = image_file(fw_mdt, &size);
\tif (header == NULL) {
\t\treturn false;
\t}
\timage.header = header;
\timage.header_size = size;
\tcount = size >= 52 + 2 * 32 ? header[44] | header[45] << 8 : 0;
\tif (memcmp(header, "\177ELF\\1", 5) != 0 || count < 3 || count > MAX_SEGMENTS || 52 + 32 * count > size || size > PAGE_SIZE) {
\t\ttell("adsp: %u: fw/%s is not such a header (%02x %02x %02x %02x, %u segments, %llu bytes)\n", step, fw_mdt, header[0],
\t\t    header[1], header[2], header[3], count, size);
\t\tgoto fail;
\t}
\t/* First pass: the image's own span; the DTB image is relocated into its carveout. */
\tfor (uint32_t i = 0; i < count; i++) {
\t\tmemcpy(&segment, header + 52 + 32 * i, sizeof(segment));
\t\tif (MDT_HASH(segment.flags)) {
\t\t\thashes = segment.file_size;
\t\t}
\t\tif (segment.type != 1 || MDT_HASH(segment.flags) || segment.memory_size == 0) {
\t\t\tcontinue;
\t\t}
\t\tif (segment.file_size > segment.memory_size) {
\t\t\tgoto fail;
\t\t}
\t\tlowest = segment.paddr < lowest ? segment.paddr : lowest;
\t\thighest = segment.paddr + segment.memory_size > highest ? segment.paddr + segment.memory_size : highest;
\t}
\tif (lowest == ~0u || highest == 0 || highest < lowest) {
\t\tgoto fail;
\t}
\t/* Second pass: files and placement relative to the image's lowest address. */
\tfor (uint32_t i = 0; i < count; i++) {
\t\tchar name[24];
\t\tuint32_t at;

\t\tmemcpy(&segment, header + 52 + 32 * i, sizeof(segment));
\t\tif (segment.type != 1 || MDT_HASH(segment.flags) || segment.memory_size == 0) {
\t\t\tcontinue;
\t\t}
\t\tat = segment.paddr - lowest;
\t\tif ((uint64_t)at + segment.memory_size > fw_size) {
\t\t\ttell("adsp: %u: segment %u (%#x, %#x bytes) is not within the %#x-byte region at %#x\n", step, i, segment.paddr,
\t\t\t    segment.memory_size, fw_size, fw_base);
\t\t\tgoto fail;
\t\t}
\t\timage.segment[image.segments].at = at;
\t\timage.segment[image.segments].file_size = segment.file_size;
\t\timage.segment[image.segments].memory_size = segment.memory_size;
\t\timage.segment[image.segments].file = NULL;
\t\tif (segment.file_size != 0) {
\t\t\tuint64_t file_size = 0;

\t\t\tsnprintf(name, sizeof(name), fw_fmt, i);
\t\t\timage.segment[image.segments].file = image_file(name, &file_size);
\t\t\tif (image.segment[image.segments].file == NULL) {
\t\t\t\tgoto fail;
\t\t\t}
\t\t\tif (file_size != segment.file_size) {
\t\t\t\ttell("adsp: %u: fw/%s has %llu bytes, the header says %u\n", step, name, file_size, segment.file_size);
\t\t\t\timage.segments++;               /* (for its file to be given back) */
\t\t\t\tgoto fail;
\t\t\t}
\t\t\tfiles += file_size;
\t\t}
\t\timage.segments++;
\t}
\tif (image.segments == 0 || (!fw_split_hash && 52 + 32 * count + (uint64_t)hashes != size)) {
\t\ttell("adsp: %u: not what TrustZone takes: %u segments, the header file has %llu bytes, the header %u and the hashes %u\n",
\t\t    step, image.segments, size, 52 + 32 * count, hashes);
\t\tgoto fail;
\t}
\timage.header = header;
\timage.header_size = size;
\timage.size = (uint32_t)(((uint64_t)highest - lowest + 0xfff) & ~0xfffull);
\ttell("adsp: %u: the image is whole: a header of %llu bytes (%u of hashes), %u segments, %llu bytes of files, %#x "
\t    "bytes to place at %#x (region %#x bytes)\n", step, size, hashes, image.segments, files, image.size, fw_base, fw_size);
\treturn true;
fail:
\timage_forget();
\timage.segments = 0;
\treturn false;
}

/* ---- step 3""",
    "parameterised step_firmware",
)

# 6. step_auth and step_image use the firmware parameters.
sub(
    r'scm\("to take the audio DSP.s header", SCM_PAS_INIT_IMAGE, SCM_VALUE_AND_BUFFER, PAS_ADSP, kvtophys\(page\)',
    r'scm("to take the audio DSP\'s header", SCM_PAS_INIT_IMAGE, SCM_VALUE_AND_BUFFER, fw_pas, kvtophys(page)',
    "auth pas",
)
sub(
    r'scm\("where the image will be", SCM_PAS_MEM_SETUP, SCM_THREE_VALUES, PAS_ADSP, ADSP_MEMORY, image.size',
    r'scm("where the image will be", SCM_PAS_MEM_SETUP, SCM_THREE_VALUES, fw_pas, fw_base, image.size',
    "mem setup",
)
sub(
    r'printf\("adsp: %u: TrustZone takes the place: %#x bytes at %#x\\n", step, image.size, ADSP_MEMORY\);',
    'printf("adsp: %u: TrustZone takes the place: %#x bytes at %#x\\n", step, image.size, fw_base);',
    "mem setup log",
)
sub(
    r'dsp_memory = \(volatile uint64_t \*\)ml_io_map_unmappable\(ADSP_MEMORY, ADSP_MEMORY_SIZE, VM_WIMG_WCOMB\);',
    r'dsp_memory = (volatile uint64_t *)ml_io_map_unmappable(fw_base, fw_size, VM_WIMG_WCOMB);',
    "image map",
)
sub(
    r'snprintf\(last_write, sizeof\(last_write\), "step %u wrote the image at %#x", step, ADSP_MEMORY\);',
    r'snprintf(last_write, sizeof(last_write), "step %u wrote the image at %#x", step, fw_base);',
    "image log",
)
sub(
    r'ml_io_unmap\(\(vm_offset_t\)dsp_memory, ADSP_MEMORY_SIZE\);',
    r'ml_io_unmap((vm_offset_t)dsp_memory, fw_size);',
    "image unmap",
    count=2,
)

# 7. DTB wrappers after step_image().
sub(
    r"\timage_written = wrong == 0;\n\timage_forget\(\);.*?\n\treturn image_written;\n\}\n\n/\* ---- step 6",
    r"""\timage_written = wrong == 0;
\timage_forget();                         /* (it is in the DSP's memory now: what was read of the root, given back) */
\treturn image_written;
}

/* A4: the DSP's own device tree is a separate PAS image. GT5 Pro reserves
 * 0xa2600000 0x80000 for it (q6_adsp_dtb_region in vendor_boot's DTB). */
static bool
step_header_dtb(void)
{
\tvm_offset_t page = 0;
\tuint64_t answer = ~0ull;
\tint32_t result;

\tif (image.segments == 0) {
\t\treturn false;
\t}
\tannounce("hand the audio DSP's device tree header to TrustZone and tell it where the tree will be");
\tif (kmem_alloc(kernel_map, &page, PAGE_SIZE, KMA_KOBJECT | KMA_ZERO | KMA_DATA, VM_KERN_MEMORY_IOKIT) != KERN_SUCCESS) {
\t\ttell("adsp: %u: no memory for the device tree's header\n", step);
\t\treturn false;
\t}
\tmemcpy((void *)page, image.header, image.header_size);
\tfor (vm_offset_t line = page; line < page + PAGE_SIZE; line += 64) {
\t\t__asm__ volatile ("dc civac, %0" : : "r" (line));
\t}
\tsettle();
\tresult = scm("to take the audio DSP's device tree header", SCM_PAS_INIT_IMAGE, SCM_VALUE_AND_BUFFER, fw_pas, kvtophys(page), 0,
\t    &answer);
\tif (result != 0 || answer != 0) {
\t\ttell("adsp: %u: TRUSTZONE DOES NOT TAKE THE DEVICE TREE HEADER: %d, %#llx\n", step, result, answer);
\t\treturn false;
\t}
\tresult = scm("where the device tree will be", SCM_PAS_MEM_SETUP, SCM_THREE_VALUES, fw_pas, fw_base, image.size, &answer);
\tif (result != 0 || answer != 0) {
\t\ttell("adsp: %u: TRUSTZONE DOES NOT TAKE THE DEVICE TREE PLACE: %d, %#llx\n", step, result, answer);
\t\treturn false;
\t}
\ttell("adsp: %u: TrustZone takes the device tree: %#x bytes at %#x\n", step, image.size, fw_base);
\treturn true;
}

static bool
step_dtb(void)
{
\tbool ok;

\tfw_base = DTB_MEMORY;
\tfw_size = DTB_MEMORY_SIZE;
\tfw_pas = PAS_DTB;
\tfw_mdt = "adsp_dtb.mdt";
\tfw_fmt = "adsp_dtb.b%02u";
\tfw_split_hash = true;      /* its hash segment is separate, not appended to the .mdt */

\tannounce("hand the audio DSP's device tree to TrustZone, place it in its carveout, and let the DSP use it");
\tok = step_firmware() && step_header_dtb() && step_image();
\tif (ok) {
\t\tuint64_t answer = ~0ull;
\t\tint32_t result = scm("to authenticate the audio DSP's device tree", SCM_PAS_AUTH_AND_RESET, SCM_ONE_VALUE, PAS_DTB, 0, 0,
\t\t    &answer);

\t\tif (result != 0 || answer != 0) {
\t\t\ttell("adsp: %u: TRUSTZONE DOES NOT START THE DSP'S DEVICE TREE: %d, %#llx\n", step, result, answer);
\t\t\tok = false;
\t\t} else {
\t\t\ttell("adsp: %u: TRUSTZONE HAS STARTED THE DSP'S DEVICE TREE\n", step);
\t\t}
\t}
\tfw_adsp_defaults();
\tif (!ok) {
\t\ttell("adsp: %u: THE DSP'S DEVICE TREE WAS NOT STARTED\n", step);
\t}
\treturn ok;
}

/* ---- step 6""",
    "dtb wrapper",
)

# 8. Vote the rails at the highest available level, and run the DTB before the ADSP.
sub(r"if \(!rails\(384\)\) \{", r"if (!rails(0xffffu)) {", "max rail vote")
sub(
    r'\tresult = scm\("to authenticate the audio DSP.s image and start it", SCM_PAS_AUTH_AND_RESET',
    r"""\tif (!step_dtb()) {
\t\tlck_mtx_unlock(&dsp_lock);
\t\treturn false;
\t}
\tresult = scm("to authenticate the audio DSP's image and start it", SCM_PAS_AUTH_AND_RESET""",
    "dtb before start",
)

# re.sub's replacement processing turns \n inside C string literals into real
# newlines. Put them back as the two characters the C compiler expects.
def fix_c_string_newlines(text):
    out = []
    in_str = False
    esc = False
    for ch in text:
        if in_str:
            if esc:
                out.append(ch); esc = False; continue
            if ch == '\\':
                out.append(ch); esc = True; continue
            if ch == '"':
                out.append(ch); in_str = False; continue
            if ch == '\n':
                out.append('\\n'); continue
            out.append(ch)
        else:
            if ch == '"':
                in_str = True
            out.append(ch)
    return ''.join(out)

s = fix_c_string_newlines(s)
s = s.replace('\x7fELF\\1', '\\177ELF\\1')
open(SRC, "w", encoding="utf-8").write(s)
print("PATCHED", SRC, len(s))
