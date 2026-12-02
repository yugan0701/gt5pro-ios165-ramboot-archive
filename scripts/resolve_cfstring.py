#!/usr/bin/env python3
"""Resolve CFString object at given VMAs by reading __cfstring struct -> data pointer."""
import struct

BIN = '/root/gt5pro-build/refs/HackiOS-Ace5/ios165/rootfs/usr/libexec/backboardd'
data = open(BIN, 'rb').read()
def u64(o): return struct.unpack_from('<Q', data, o)[0]
def u32(o): return struct.unpack_from('<I', data, o)[0]

# section headers from objdump: __cfstring VMA 0x1000ddbf8 size 0x7d60, need fileoff.
# Parse LC_SEGMENT_64
ncmds = u32(16); off = 32; secs={}
for _ in range(ncmds):
    cmd, cmdsize = u32(off), u32(off+4)
    if cmd == 0x19:
        nsects = u32(off+64); so = off+72
        for j in range(nsects):
            name = data[so:so+16].rstrip(b'\0').decode()
            addr = u64(so+32); size=u64(so+40); fo=u32(so+48)
            secs[name]=(addr,size,fo); so+=80
    off+=cmdsize

def v2o(v):
    for n,(a,s,fo) in secs.items():
        if a<=v<a+s: return fo+(v-a)
    return None

def read_cstr(v):
    o=v2o(v)
    if o is None: return None
    e=data.find(b'\0',o,o+300)
    if e<0: return None
    s=data[o:e]
    if s and all(32<=c<127 for c in s): return s.decode()
    return None

def resolve(v):
    o=v2o(v)
    if o is None: return 'no section'
    # A CFString: isa(8), flags(8), dataPtr(8), len(8) OR inline. Try dataPtr at +0x10.
    out=[]
    for delta in (0x10, 0x18):
        p=u64(o+delta)
        s=read_cstr(p)
        if s: out.append(('+%x'%delta, hex(p), s))
    # also try treating v itself as cstr
    s=read_cstr(v)
    if s: out.append(('raw', hex(v), s))
    return out

targets=[0x1000ded18,0x1000df798,0x1000e15d8,0x1000e20d8,0x1000e2118,0x1000e22b8]
for t in targets:
    print(hex(t), '->', resolve(t))
