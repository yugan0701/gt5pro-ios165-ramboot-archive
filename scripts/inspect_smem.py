import re
p = "/root/gt5pro-build/refs/HackiOS-Ace5/xnu-src/xnu-8796.121.2/bsd/dev/redwood_adsp.c"
lines = open(p).read().split("\n")

def show(title, pattern, nlines=40, count=1):
    print("\n=== " + title + " ===")
    shown = 0
    for i, l in enumerate(lines):
        if re.search(pattern, l):
            print("\n".join(f"{j+1}: {lines[j]}" for j in range(i, min(len(lines), i+nlines))))
            shown += 1
            if shown >= count:
                break

show("smem_item fn", r"^smem_item\(", 35, 1)
show("smem_word fn", r"^smem_word\(", 20, 1)
show("step_smem fn", r"^step_smem\(", 45, 1)
show("smem block + consts", r"struct block smem|SMEM_PHYS|SMEM_SIZE|#define ITEM_", 1, 30)
