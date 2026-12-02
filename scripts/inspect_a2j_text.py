import json

src = r"C:\Users\李世伟\.workbuddy\projects\c-Users-李世伟-WorkBuddy-2026-11-30-00-06-02\730ff000-d4cc-427c-aa83-a29bd0e2c259.jsonl"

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
with open(src, "r", encoding="utf-8", errors="replace") as f:
    for lineno, line in enumerate(f, 1):
        if "A2J_PATCH_OK" not in line:
            continue
        try:
            obj = json.loads(line)
        except Exception:
            continue
        for text in walk(obj):
            if "A2J_PATCH_OK" not in text:
                continue
            n += 1
            if n > 3:
                break
            print("=== line %d text len %d ===" % (lineno, len(text)))
            i = text.find("A2J_PATCH_OK")
            print(text[max(0, i - 6000):i + 2000])
        if n > 3:
            break
