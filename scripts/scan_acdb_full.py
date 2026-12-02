#!/usr/bin/env python3
"""Static inventory of Qualcomm ACDB/QWSP audio calibration files."""
import re
import struct
import sys
from collections import Counter


def printable_strings(data, minlen=5):
    for m in re.finditer(rb'[ -~]{%d,}' % minlen, data):
        yield m.start(), m.group().decode('ascii', 'replace')


def top_chunks(data):
    out = []
    for off in range(0, len(data) - 8):
        tag = data[off:off + 4]
        if not (tag.isalpha() and tag.isupper()):
            continue
        size = struct.unpack_from('<I', data, off + 4)[0]
        if 8 <= size <= len(data) - off and size % 4 == 0:
            out.append((off, tag.decode('ascii'), size))
    return out


def summarize(path):
    data = open(path, 'rb').read()
    print('===', path, 'size', len(data), '===')
    print('magic', data[:16].hex(), repr(data[:16]))
    hits = []
    keywords = re.compile(r'speaker|graph|wsa|swr|soundwire|playback|device|sink|source|aptx|acdb|rx', re.I)
    for off, text in printable_strings(data):
        if keywords.search(text):
            hits.append((off, text))
    print('keyword strings:', len(hits))
    for off, text in hits[:120]:
        print('  %08x %s' % (off, text[:180]))
    chunks = top_chunks(data)
    print('top chunks:', len(chunks))
    for off, tag, size in chunks[:80]:
        print('  %08x %s size=%d' % (off, tag, size))
    if 'acdb' in path.lower().split('/')[-1]:
        tags = Counter(tag for _, tag, _ in chunks)
        print('chunk tags:', tags.most_common())
        # Dump TLV-like words around speaker hits.
        for off, text in hits[:8]:
            if 'speaker' not in text.lower():
                continue
            print('--- speaker context', hex(off), text[:120])
            lo = max(0, off - 128)
            hi = min(len(data), off + len(text) + 192)
            for p in range(lo, hi, 16):
                chunk = data[p:p + 16]
                print('  %08x  %s  %s' % (
                    p,
                    ' '.join('%02x' % b for b in chunk),
                    ''.join(chr(b) if 32 <= b < 127 else '.' for b in chunk)))


for path in sys.argv[1:]:
    summarize(path)
