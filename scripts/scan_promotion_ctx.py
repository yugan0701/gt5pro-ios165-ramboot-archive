#!/usr/bin/env python3
import re, glob
files = glob.glob('/root/gt5pro-build/refs/HackiOS-Ace5/ios165/20F66__iPhone10,3_6/dyld_shared_cache_arm64*')
# Focus on Capability keys that MobileGestalt answers; these are short ASCII strings
# that backboardd/CoreAnimation may query via MGCopyAnswer.
keys = [b'RequiresProMotionOptOut', b'DisplayBrightnessMaxRefreshRate',
        b'DisplayBrightnessMinRefreshRate', b'MaxRefreshRate']
for f in files:
    d = open(f, 'rb').read()
    for k in keys:
        hits = [m.start() for m in re.finditer(re.escape(k), d)]
        for i in hits[:6]:
            print('%-38s %-34s %s' % (f.split('/')[-1], k.decode(), hex(i)))
            print('   ', repr(d[max(0, i-100):i+len(k)+60]))
