import json
path = r"C:\Users\李世伟\.workbuddy\projects\c-Users-李世伟-WorkBuddy-2026-11-30-00-06-02\730ff000-d4cc-427c-aa83-a29bd0e2c259.jsonl"
needle = "load_state, name: adsp"

def walk(x):
    if isinstance(x, dict):
        for v in x.values():
            yield from walk(v)
    elif isinstance(x, list):
        for v in x:
            yield from walk(v)
    elif isinstance(x, str):
        yield x

n = 0
with open(path, "r", encoding="utf-8", errors="replace") as f:
    for lineno, line in enumerate(f, 1):
        if needle not in line:
            continue
        try:
            obj = json.loads(line)
        except Exception:
            continue
        for text in walk(obj):
            if needle not in text:
                continue
            n += 1
            if n > 8:
                break
            i = text.find(needle)
            print("=== line %d ===" % lineno)
            print(text[max(0, i - 1500):i + 2500])
        if n > 8:
            break
