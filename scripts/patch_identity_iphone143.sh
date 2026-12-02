#!/bin/bash
# Phase 1 (iPhone14,3 capability route): spoof device-tree identity from
# D22AP / iPhone10,3 (iPhone X, no ProMotion) to D64AP / iPhone14,3
# (iPhone 13 Pro Max, ProMotion). Only 4 equal-length fields in identity_root
# are changed; the arm64 userland, dyld cache, kernel and chip-id are untouched.
set -euo pipefail
ID=/root/gt5pro-build/refs/HackiOS-Ace5/xnuloader/identity.h
cp -a "$ID" "$ID.bak.pre143.$(date +%s)"
python3 - "$ID" <<'PY'
import sys, re
p = sys.argv[1]
s = open(p).read()
m = re.search(r'(static const unsigned char identity_root_data\[\] = \{)(.*?)(\};)', s, re.S)
assert m, 'identity_root_data not found'
body = m.group(2)
bs = bytes(int(x, 16) for x in re.findall(r'0x([0-9a-fA-F]{2})', body))
orig = bs

def rep(old, new):
    global bs
    n = bs.count(old)
    assert n > 0, 'not found: ' + repr(old)
    bs = bs.replace(old, new)
    print('replaced %-18s -> %-18s x%d' % (repr(old), repr(new), n))

# target-type (offset 0, len 4): D22\0 -> D64\0
rep(b'D22\x00', b'D64\x00')
# target-sub-type (off 15) + compatible (off 21): D22AP\0 -> D64AP\0
rep(b'D22AP\x00', b'D64AP\x00')
# compatible + model (off 47): iPhone10,3 -> iPhone14,3 (10 chars, same length)
rep(b'iPhone10,3', b'iPhone14,3')

assert len(bs) == len(orig), 'length changed!'
lines = []
for i in range(0, len(bs), 16):
    chunk = bs[i:i+16]
    lines.append('\t' + ', '.join('0x%02x' % b for b in chunk) + ',\n')
newbody = '\n' + ''.join(lines)
s = s[:m.start(2)] + newbody + s[m.end(2):]
open(p, 'w').write(s)
print('patched', p, 'bytes', len(bs))
PY
echo '=== verify identity_root ==='
python3 - <<'PY'
import re
s = open('/root/gt5pro-build/refs/HackiOS-Ace5/xnuloader/identity.h').read()
props = re.findall(r'\{ "([^"]+)", (\d+), (\d+) \}', s.split('identity_root_data')[0])
data = bytes(int(x, 16) for x in re.findall(r'0x([0-9a-f]{2})',
             s.split('identity_root_data[] = {')[1].split('};')[0]))
for n, o, l in props:
    o, l = int(o), int(l)
    print('%-20s %r' % (n, data[o:o+l]))
PY
echo IDENTITY_PATCH_OK
