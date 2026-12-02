#!/usr/bin/env python3
import bz2, gzip, lzma, sys, zlib
p = sys.argv[1]
d = open(p, 'rb').read()
print('size', len(d), 'magic', d[:32].hex())
for skip in (0, 4, 8, 12, 16, 20, 24, 28, 32, 48, 64):
    b = d[skip:]
    for name, fn in (('zlib', lambda x: zlib.decompress(x)),
                     ('raw-deflate', lambda x: zlib.decompress(x, -15)),
                     ('gzip', gzip.decompress),
                     ('bz2', bz2.decompress),
                     ('lzma', lzma.decompress)):
        try:
            out = fn(b)
        except Exception:
            continue
        print('OK', name, 'skip', skip, 'out', len(out), repr(out[:200]))
        open(p + '.decompressed', 'wb').write(out)
        raise SystemExit(0)
print('NO_DECOMPRESS')
