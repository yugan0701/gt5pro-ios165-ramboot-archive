#!/usr/bin/env python3
import sys
p = sys.argv[1]
needle = sys.argv[2].encode()
d = open(p,'rb').read()
pos = 0
n = 0
while True:
    i = d.find(needle, pos)
    if i < 0: break
    lo = max(0, i-96); hi = min(len(d), i+160)
    print('=== hit', n, 'at', hex(i), '===')
    for off in range(lo, hi, 16):
        chunk = d[off:off+16]
        print(f'{off:08x}  ' + ' '.join(f'{b:02x}' for b in chunk) + '  ' + ''.join(chr(b) if 32<=b<127 else '.' for b in chunk))
    pos = i + 1
    n += 1
    if n >= 4: break
