#!/usr/bin/env python3
"""Prepare battmgr/ADSP recovery: verify build chain, IPCC fix, firmware, cmdline knobs. Read-only first."""
import subprocess

def run(cmd, limit=8000):
    try:
        return subprocess.run(cmd, shell=True, capture_output=True, text=True, timeout=120).stdout[:limit]
    except Exception as e:
        return str(e)

ROOT = "/root/gt5pro-build/refs/HackiOS-Ace5"

SECTIONS = {
    "=== kernel build scripts ===":
        f"ls -lh {ROOT}/build*.sh {ROOT}/tools/ace5/build*.sh 2>/dev/null | head -20; "
        f"grep -rln 'mach.ace5-public' {ROOT} --include='*.sh' 2>/dev/null | head -15",

    "=== how mach.ace5-public was built (last compile cmd in history) ===":
        "grep -iE 'build-kernel|mach.ace5-public|aced|clang.*arm64.*xnu' /root/.bash_history 2>/dev/null | tail -15",

    "=== IPCC usage context in redwood_adsp.c ===":
        f"sed -n '613,625p' {ROOT}/xnu-src/xnu-8796.121.2/bsd/dev/redwood_adsp.c; "
        f"grep -n '0x00408000\\|0x408000\\|0x406000' {ROOT}/xnu-src/xnu-8796.121.2/bsd/dev/redwood_adsp.c | head -20",

    "=== DTB IPCC address (device-clean.dtb strings) ===":
        "strings /root/gt5pro-build/device-collect/device-clean.dtb 2>/dev/null | grep -iE 'ipcc|lpass|adsp' | head -20",

    "=== RPMh v3 / TrustZone retry present? ===":
        f"grep -nE 'RSC_IRQ_ENABLE|RPMh HAS DONE|2000|interrupted|rx0 == 2|rx0 == 6|RSC major 3' "
        f"{ROOT}/xnu-src/xnu-8796.121.2/bsd/dev/redwood_adsp.c | head -30",

    "=== battmgr gate: adsp=1 triggers battmgr_thread? ===":
        f"sed -n '2810,2840p' {ROOT}/xnu-src/xnu-8796.121.2/bsd/dev/redwood_adsp.c",

    "=== how redwood_battery.c accepts DSP values ===":
        f"grep -nE 'from_dsp|redwood_battery_report|battery_from_dsp' {ROOT}/xnu-src/xnu-8796.121.2/bsd/dev/redwood_battery.c | head -20",
}

for title, cmd in SECTIONS.items():
    print("\n" + title)
    print("-" * len(title))
    print(run(cmd))
