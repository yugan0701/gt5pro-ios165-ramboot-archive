#!/usr/bin/env python3
"""Inspect current ADSP kernel/firmware state, read-only."""
import subprocess

def run(cmd, limit=6000):
    try:
        return subprocess.run(cmd, shell=True, capture_output=True, text=True, timeout=90).stdout[:limit]
    except Exception as e:
        return str(e)

ROOT = "/root/gt5pro-build/refs/HackiOS-Ace5"
SECTIONS = {
    "=== available kernels ===":
        f"ls -lh {ROOT}/out/giulia-kernel/mach.* 2>/dev/null; sha256sum {ROOT}/out/giulia-kernel/mach.ace5-public 2>/dev/null",

    "=== adsp strings in delivered kernel ===":
        f"strings {ROOT}/out/giulia-kernel/mach.ace5-public 2>/dev/null | grep -iE 'battmgr|NOT A WORD|THE AUDIO DSP|PMIC_RTR|adsp:|BATT_CAPACITY|from DSP|battery_from_dsp' | head -40",

    "=== firmware dirs content ===":
        f"echo '--- adsp-fw-a2b ---'; ls -lh {ROOT}/local/adsp-fw-a2b/ | head -8; "
        f"echo 'count/size:'; ls {ROOT}/local/adsp-fw-a2b/adsp.b* 2>/dev/null | wc -l; du -sh {ROOT}/local/adsp-fw-a2b/; "
        f"echo '--- system-metal.a2d/fw ---'; ls -lh {ROOT}/local/system-metal.a2d/fw/ | head -8; "
        f"echo 'count/size:'; ls {ROOT}/local/system-metal.a2d/fw/adsp.b* 2>/dev/null | wc -l; du -sh {ROOT}/local/system-metal.a2d/fw/",

    "=== adsp mdt identity / hash ===":
        f"sha256sum {ROOT}/local/adsp-fw-a2b/adsp.mdt {ROOT}/local/system-metal.a2d/fw/adsp.mdt 2>/dev/null; "
        f"echo '--- mdt strings ---'; strings {ROOT}/local/system-metal.a2d/fw/adsp.mdt | head -25",

    "=== build scripts for adsp kernel variants ===":
        f"ls -1 /mnt/c/gt5boot/*a2* 2>/dev/null | head -40; "
        f"find {ROOT} -maxdepth 3 -name 'build_audio_a2*.sh' 2>/dev/null | head -20",

    "=== current adsp driver git status ===":
        f"cd {ROOT} && git status --short 2>/dev/null | head -20; "
        f"grep -c 'battmgr_thread' {ROOT}/xnu-src/xnu-8796.121.2/bsd/dev/redwood_adsp.c",

    "=== redwood_adsp.c battmgr section 2608-2655 ===":
        f"sed -n '2608,2655p' {ROOT}/xnu-src/xnu-8796.121.2/bsd/dev/redwood_adsp.c",

    "=== adsp init gate / boot-arg ===":
        f"grep -nE 'adsp=1|adsp_wanted|adsp_requested|PE_parse_boot_argn\\(\"adsp\"|battmgr.wanted|battmgr=1' "
        f"{ROOT}/xnu-src/xnu-8796.121.2/bsd/dev/redwood_adsp.c | head -40",
}

for title, cmd in SECTIONS.items():
    print("\n" + title)
    print("-" * len(title))
    print(run(cmd))
