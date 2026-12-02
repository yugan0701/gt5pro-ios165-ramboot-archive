#!/usr/bin/env python3
import glob,re,sys
pat = sys.argv[1] if len(sys.argv)>1 else 'i2s'
files = sorted(glob.glob('/root/gt5pro-build/refs/HackiOS-Ace5/local/system-metal.a2d/fw/adsp.b*'))
hits=[]
for f in files:
    d=open(f,'rb').read()
    for m in re.finditer(rb'[ -~]{8,}', d):
        s=m.group().decode('ascii','ignore')
        if pat.lower() in s.lower():
            hits.append((f.split('/')[-1], s[:160]))
print('FILES', len(files), 'HITS', len(hits))
for f,s in hits[:60]:
    print(f, '|', s)
