#!/usr/bin/env python3
"""Determine which ADSP firmware the A2 attempts used, and whether a correct one exists."""
import subprocess, glob, os

def run(cmd, limit=5000):
    try:
        return subprocess.run(cmd, shell=True, capture_output=True, text=True, timeout=90).stdout[:limit]
    except Exception as e:
        return str(e)

ROOT = "/root/gt5pro-build/refs/HackiOS-Ace5"

SECTIONS = {
    "=== all adsp firmware copies on the system ===":
        "find /root /mnt/c/gt5boot -type f -name 'adsp.mdt' 2>/dev/null | while read f; do "
        "d=$(dirname \"$f\"); n=$(ls \"$d\"/adsp.b?? 2>/dev/null | wc -l); "
        "s=$(du -sh \"$d\" 2>/dev/null | cut -f1); echo \"$s  b-files=$n  $d\"; done",

    "=== A2 build scripts and which firmware path they used ===":
        f"grep -rn 'adsp-fw\\|system-metal.a2d\\|firmware_mnt\\|shoudongtiqu\\|adsp.mdt' "
        f"{ROOT} --include='*.sh' --include='*.py' 2>/dev/null | head -60",

    "=== current delivered system.apfs — does it contain firmware? ===":
        f"ls -lh /mnt/c/gt5boot/system.apfs 2>/dev/null; "
        f"strings /mnt/c/gt5boot/system.apfs 2>/dev/null | grep -m5 'adsp.mdt\\|adsp.b\\|firmware'",

    "=== device-collect: original firmware from phone ===":
        f"find /root/gt5pro-build/device-collect -type f \\( -iname '*adsp*' -o -iname '*firmware*' \\) 2>/dev/null | head -30",

    "=== a2d firmware origin docs ===":
        f"find /root/gt5pro-build -type f -name '*.md' -o -name '*.txt' 2>/dev/null | "
        f"xargs grep -l 'system-metal.a2d\\|adsp-fw-a2b' 2>/dev/null | head -10",

    "=== b-file sizes in system-metal.a2d/fw (full firmware?) ===":
        f"ls -lh {ROOT}/local/system-metal.a2d/fw/adsp.b* 2>/dev/null | tail -8; "
        f"echo '--- total ---'; du -ch {ROOT}/local/system-metal.a2d/fw/adsp.b* 2>/dev/null | tail -1",
}

for title, cmd in SECTIONS.items():
    print("\n" + title)
    print("-" * len(title))
    print(run(cmd))
