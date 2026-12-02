#!/usr/bin/env python3
import struct, sys
p = sys.argv[1]
out = sys.argv[2]
data = open(p, 'rb').read()
magic = b'\xd0\x0d\xfe\xed'
pos = 0
hits = []
while True:
    i = data.find(magic, pos)
    if i < 0:
        break
    hits.append(i)
    pos = i + 1
print('FDT magic offsets:', [hex(x) for x in hits])
for i in hits:
    # fdt_header: magic, totalsize, off_dt_struct, off_dt_strings, off_mem_rsvmap, version...
    try:
        totalsize = struct.unpack_from('>I', data, i + 4)[0]
    except Exception:
        continue
    if 0 < totalsize < len(data) - i:
        blob = data[i:i+totalsize]
        open(out, 'wb').write(blob)
        print('wrote', out, 'from', hex(i), 'size', totalsize)
        break
