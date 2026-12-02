path = r"C:\Users\李世伟\.workbuddy\projects\c-Users-李世伟-WorkBuddy-2026-11-30-00-06-02\730ff000-d4cc-427c-aa83-a29bd0e2c259.jsonl"
needle = "patched rails() markers"
with open(path, "r", encoding="utf-8", errors="replace") as f:
    for lineno, line in enumerate(f, 1):
        start = 0
        while True:
            i = line.find(needle, start)
            if i < 0:
                break
            print("=== line %d offset %d ===" % (lineno, i))
            print(line[max(0, i - 1000):i + 8000])
            start = i + len(needle)
