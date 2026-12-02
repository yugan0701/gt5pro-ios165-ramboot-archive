import json

src = r"C:\Users\李世伟\.workbuddy\projects\c-Users-李世伟-WorkBuddy-2026-11-30-00-06-02\730ff000-d4cc-427c-aa83-a29bd0e2c259.jsonl"
out = r"C:\gt5boot\a2j_patch_recovered.py"

def walk(x):
    if isinstance(x, dict):
        for v in x.values():
            yield from walk(v)
    elif isinstance(x, list):
        for v in x:
            yield from walk(v)
    elif isinstance(x, str):
        yield x

found = 0
with open(src, "r", encoding="utf-8", errors="replace") as f, open(out, "w", encoding="utf-8") as w:
    for lineno, line in enumerate(f, 1):
        if "patched rails() markers" not in line:
            continue
        try:
            obj = json.loads(line)
        except Exception:
            continue
        for text in walk(obj):
            if "<<'PY'" not in text or "A2J_PATCH_OK" not in text:
                continue
            start = text.find("<<'PY'") + len("<<'PY'")
            end = text.find("\nPY\n", start)
            if end < 0:
                continue
            py = text[start:end].lstrip("\n")
            w.write("# recovered from JSONL line %d\n" % lineno)
            w.write(py)
            found += 1
            print("RECOVERED line %d, %d chars" % (lineno, len(py)))
            break
print("TOTAL=%d" % found)
