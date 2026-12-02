#!/usr/bin/env python3
import struct, sys
p = sys.argv[1]
d = open(p, 'rb').read()

def hexdump(off, n=256):
    for q in range(off, min(len(d), off+n), 16):
        c = d[q:q+16]
        print('  %08x  %s  %s' % (q, ' '.join('%02x' % b for b in c), ''.join(chr(b) if 32 <= b < 127 else '.' for b in c)))

chunks = []
for off in range(0, len(d)-8):
    tag = d[off:off+4]
    if tag.isalpha() and tag.isupper():
        size = struct.unpack_from('<I', d, off+4)[0]
        if 8 <= size <= len(d)-off and size % 4 == 0:
            chunks.append((off, tag.decode(), size))
for off, tag, size in chunks:
    if tag in ('GKVT', 'GKVL', 'POOL', 'GPRO', 'MODM'):
        print('===', tag, hex(off), size, '===')
        hexdump(off, 320)
        # Try nested TLV interpretations at data start.
        for mode in ('le', 'be'):
            q = off + 8
            vals = []
            for _ in range(8):
                if q+8 > off+size: break
                a, b = struct.unpack_from('<II' if mode == 'le' else '>II', d, q)
                vals.append((hex(q), hex(a), b))
                if b < 8 or b > size: break
                q += b
            print('  nested', mode, vals[:8])
