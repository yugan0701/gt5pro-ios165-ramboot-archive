import json

path = r"C:\Users\李世伟\.workbuddy\projects\c-Users-李世伟-WorkBuddy-2026-11-30-00-06-02\730ff000-d4cc-427c-aa83-a29bd0e2c259.jsonl"
markers = ["patched rails() markers", "A2j", "about to write ipcc listened"]
count = 0
with open(path, "r", encoding="utf-8", errors="replace") as f:
    for lineno, line in enumerate(f, 1):
        if not any(m in line for m in markers):
            continue
        count += 1
        if count > 12:
            break
        print("=== JSONL line %d ===" % lineno)
        try:
            obj = json.loads(line)
        except Exception:
            print(line[:4000].replace("\\n", "\n"))
            continue
        texts = []
        def walk(x):
            if isinstance(x, dict):
                for v in x.values():
                    walk(v)
            elif isinstance(x, list):
                for v in x:
                    walk(v)
            elif isinstance(x, str):
                texts.append(x)
        walk(obj)
        for text in texts:
            if any(m in text for m in markers):
                print(text[:12000])
                print("---")
