import json, sys
path = r"C:\Users\李世伟\.workbuddy\projects\c-Users-李世伟-WorkBuddy-2026-11-30-00-06-02\730ff000-d4cc-427c-aa83-a29bd0e2c259.jsonl"
needles = sys.argv[1:]
def walk(x):
    if isinstance(x, dict):
        for v in x.values(): yield from walk(v)
    elif isinstance(x, list):
        for v in x: yield from walk(v)
    elif isinstance(x, str): yield x
counts={}
with open(path,'r',encoding='utf-8',errors='replace') as f:
    for lineno,line in enumerate(f,1):
        if not any(n in line for n in needles): continue
        try: obj=json.loads(line)
        except Exception: continue
        for text in walk(obj):
            for n in needles:
                if n not in text: continue
                counts[n]=counts.get(n,0)+1
                if counts[n]>6: continue
                i=text.find(n)
                print('=== %s line %d ==='%(n,lineno))
                print(text[max(0,i-1200):i+2200])
                print('---')
print('COUNTS',counts)
