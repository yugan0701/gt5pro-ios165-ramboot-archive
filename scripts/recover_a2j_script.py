import json
src = r"C:\Users\李世伟\.workbuddy\projects\c-Users-李世伟-WorkBuddy-2026-11-30-00-06-02\730ff000-d4cc-427c-aa83-a29bd0e2c259.jsonl"
dst = r"C:\gt5boot\build_audio_a2j_kernel.sh"

def find_content(x):
    if isinstance(x, dict):
        if str(x.get("file_path", "")).endswith("build_audio_a2j_kernel.sh") and "content" in x:
            return x["content"]
        for v in x.values():
            r = find_content(v)
            if r is not None:
                return r
    elif isinstance(x, list):
        for v in x:
            r = find_content(v)
            if r is not None:
                return r
    return None

with open(src, "r", encoding="utf-8", errors="replace") as f:
    for lineno, line in enumerate(f, 1):
        if "build_audio_a2j_kernel.sh" not in line:
            continue
        try:
            obj = json.loads(line)
        except Exception:
            continue
        content = find_content(obj)
        if not content:
            # Some transcript records embed the tool arguments as a JSON string.
            def scan_strings(x):
                if isinstance(x, dict):
                    for v in x.values():
                        r = scan_strings(v)
                        if r is not None:
                            return r
                elif isinstance(x, list):
                    for v in x:
                        r = scan_strings(v)
                        if r is not None:
                            return r
                elif isinstance(x, str):
                    if "build_audio_a2j_kernel.sh" in x:
                        try:
                            nested = json.loads(x)
                        except Exception:
                            return None
                        return find_content(nested)
                return None
            content = scan_strings(obj)
        if content:
            with open(dst, "w", encoding="utf-8", newline="\n") as w:
                w.write(content)
            print("RECOVERED line %d -> %s (%d chars)" % (lineno, dst, len(content)))
            raise SystemExit
print("NOT FOUND")
