#!/usr/bin/env python3
"""Resolve the CFString/cstring key passed to each MG* call in backboardd."""
import struct, re, subprocess

BIN = '/root/gt5pro-build/refs/HackiOS-Ace5/ios165/rootfs/usr/libexec/backboardd'
data = open(BIN, 'rb').read()

# section VMA->file offset: for this Mach-O, __text VMA 0x100002090 at file 0x4000? verify via otool -l
# We'll parse load commands to get exact fileoff for each section by name.
def u32(o): return struct.unpack_from('<I', data, o)[0]
def u64(o): return struct.unpack_from('<Q', data, o)[0]

magic = u32(0)
assert magic in (0xfeedfacf,), hex(magic)
ncmds = u32(16)
off = 32
sections = {}
for _ in range(ncmds):
    cmd, cmdsize = u32(off), u32(off+4)
    if cmd == 0x19:  # LC_SEGMENT_64
        segname = data[off+8:off+24].rstrip(b'\0').decode()
        nsects = u32(off+64)
        so = off + 72
        for j in range(nsects):
            sectname = data[so:so+16].rstrip(b'\0').decode()
            addr = u64(so+32)
            size = u64(so+40)
            fileoff = u32(so+48)
            sections[sectname] = (addr, size, fileoff, segname)
            so += 80
    off += cmdsize

def vma_to_off(v):
    for name,(addr,size,fo,seg) in sections.items():
        if addr <= v < addr+size:
            return fo + (v-addr)
    return None

def cstr_at_vma(v):
    o = vma_to_off(v)
    if o is None: return None
    end = data.find(b'\0', o, o+200)
    if end < 0: return None
    s = data[o:end]
    if all(32 <= c < 127 for c in s):
        return s.decode()
    return None

# CFString (_NSConcreteGlobalBlock style): __cfstring entries have ptr to cstring at +0x10 or +0x18
def cfstring_value(v):
    o = vma_to_off(v)
    if o is None: return None
    # try pointer at +0x10 and +0x18 (struct: isa, flags, dataPtr, len)
    for delta in (0x10, 0x18, 0x08):
        p = u64(o+delta)
        s = cstr_at_vma(p)
        if s: return s
    return None

# MG call sites: (call_addr, stub_name, x0_setup_adr_addr, adr_imm)
# From disassembly:
calls = [
 ('MGGetFloat32Answer', 0x10004b484, 0x10004b478, 618048),
]
# decode ADR: target = PC + imm (signed 19-bit high bits from instruction)
import subprocess
dis = open('/tmp/bb.dis').read().splitlines()
# Collect all ADR x0 instructions within 20 lines before each MG stub call line
mg_stubs = ['_MGCopyAnswer','_MGGetFloat32Answer','_MGGetSInt32Answer']
for i,line in enumerate(dis):
    if any(('symbol stub for: '+s) in line for s in mg_stubs):
        m = re.match(r'\s*([0-9a-f]+):', line)
        if not m: continue
        call_addr = int(m.group(1),16)
        # look back up to 12 instructions for 'adr x0, #N' and 'ldr x0, ...'
        ctx = dis[max(0,i-14):i]
        adr = None
        for cl in ctx:
            am = re.search(r'adr\tx0, #(-?\d+)', cl)
            if am:
                am_addr = re.match(r'\s*([0-9a-f]+):', cl)
                adr = (int(am_addr.group(1),16), int(am.group(1)))
        print('=== call %s at %s ===' % ([s for s in mg_stubs if ('symbol stub for: '+s) in line][0], hex(call_addr)))
        for cl in ctx[-6:]:
            print('   ', cl.strip())
        if adr:
            target = adr[0] + adr[1]
            cs = cstr_at_vma(target)
            cf = cfstring_value(target)
            print('   ADR x0 from %s + %d = %s -> cstr=%r cfstr=%r' % (hex(adr[0]), adr[1], hex(target), cs, cf))
