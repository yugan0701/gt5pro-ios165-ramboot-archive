import json, sys
path = r"C:\Users\李世伟\.workbuddy\projects\c-Users-李世伟-WorkBuddy-2026-11-30-00-06-02\730ff000-d4cc-427c-aa83-a29bd0e2c259.jsonl"
lo = int(sys.argv[1]); hi = int(sys.argv[2])
keys = sys.argv[3:]

def walk(x):
    if isinstance(x, dict):
        for v in x.values():
            yield from walk(v)
    elif isinstance(x, list):
        for v in x:
            yield from walk(v)
    elif isinstance(x, str):
        yield x

with open(path, "r", encoding="utf-8", errors="replace") as f:
    for lineno, line in enumerate(f, 1):
        if lineno < lo or lineno > hi:
            continue
        try:
            obj = json.loads(line)
        except Exception:
            continue
        for text in walk(obj):
            if not keys or any(k in text for k in keys):
                print("=== line %d ===" % lineno)
                print(text[:8000])
                print("---")
