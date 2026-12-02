#!/usr/bin/env python3
"""Extract AudioReach graph names and HASI graph-property index from ACDB."""
import re, struct, sys
p = sys.argv[1]
d = open(p, 'rb').read()

print('=== speaker graph names ===')
for m in re.finditer(rb'(\d{1,4}) \| ([A-Za-z0-9_]{4,})\x00', d):
    gid = int(m.group(1))
    name = m.group(2).decode()
    if 'speaker' in name.lower():
        print('graph %3d  off %#x  %s' % (gid, m.start(), name))

print('=== HASI graph index ===')
# GPRO is a small chunk; HASI follows it with 16-byte entries {graph_id|0xb0000000, count, offset, ?}
for off in range(0, len(d) - 8):
    if d[off:off+4] != b'HASI':
        continue
    size = struct.unpack_from('<I', d, off+4)[0]
    print('HASI at', hex(off), 'size', size)
    q = off + 12
    end = off + size
    print('  entry_count', struct.unpack_from('<I', d, off + 8)[0])
    while q + 12 <= end:
        gidword, count, ptr = struct.unpack_from('<III', d, q)
        gid = gidword & 0xffffff
        if gid and 0 < count < 64 and 0 < ptr < len(d):
            print('  graph %3d count %2d ptr %#x' % (gid, count, ptr))
        q += 12
    break
