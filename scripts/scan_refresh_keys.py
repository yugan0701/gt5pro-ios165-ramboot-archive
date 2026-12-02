#!/usr/bin/env python3
import re, glob
files = glob.glob('/root/gt5pro-build/refs/HackiOS-Ace5/ios165/20F66__iPhone10,3_6/dyld_shared_cache_arm64*')
keys = [b'maximumRefreshRate', b'minRefreshRate', b'maxRefreshRate',
        b'preferredRefreshRate', b'refreshRate', b'ProMotion',
        b'proMotion', b'variableRefresh', b'CAProMotion',
        b'SupportsProMotion', b'DisplayRefreshRate', b'MaxRefreshRate']
for f in files:
    d = open(f, 'rb').read()
    for k in keys:
        hits = [m.start() for m in re.finditer(re.escape(k), d)]
        if hits:
            print('%-28s %-14s %d  %s' % (f.split('/')[-1], k.decode(), len(hits), [hex(x) for x in hits[:4]]))
            i = hits[0]
            print('    ctx:', repr(d[max(0, i-70):i+90]))
