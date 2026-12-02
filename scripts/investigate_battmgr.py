#!/usr/bin/env python3
"""Survey battmgr / ADSP battery path across the tree. Read-only."""
import os, subprocess

ROOT = "/root/gt5pro-build/refs/HackiOS-Ace5"

def run(cmd):
    try:
        return subprocess.run(cmd, shell=True, capture_output=True, text=True, timeout=60).stdout
    except Exception as e:
        return str(e)

sections = {
    "=== battmgr / batt_mgr / battery service references ===":
        f"grep -rniE 'battmgr|batt_mgr|battery.?manager|battery.?service|batt.*proxy|IOPMPowerSource' "
        f"--include='*.c' --include='*.h' --include='*.cpp' --include='*.m' --include='*.py' "
        f"{ROOT}/xnu-src {ROOT}/userland {ROOT}/tools 2>/dev/null | head -80",

    "=== ADSP firmware / remoteproc files present? ===":
        "find /root/gt5boot /mnt/c/gt5boot /root/gt5pro-build -type f "
        "\\( -iname 'adsp.mdt' -o -iname 'adsp.b*' -o -iname '*battmgr*' -o -iname 'cdsp.mdt' \\) "
        "2>/dev/null | head -60",

    "=== redwood_adsp.c key functions ===":
        f"grep -nE 'static.*\\(|fastrpc|smd|qmi|glink| remoteproc|pas_|auth|mailbox|ipcc|NOT A WORD|whole_thread' "
        f"{ROOT}/xnu-src/xnu-8796.121.2/bsd/dev/redwood_adsp.c 2>/dev/null | head -100",

    "=== any QMI battery / PDS / SSC references in kernel ===":
        f"grep -rniE 'QMI.*BATT|BATT.*QMI|PDS|SSC|sensors.*sp' "
        f"{ROOT}/xnu-src/xnu-8796.121.2/bsd/dev --include='*.c' 2>/dev/null | head -60",

    "=== kernel battery driver full function list ===":
        f"grep -nE '^[a-zA-Z_].*\\(|^static.*\\(' {ROOT}/xnu-src/xnu-8796.121.2/bsd/dev/redwood_battery.c 2>/dev/null | head -60",

    "=== boot-args / adsp cmdline in delivered payload ===":
        "grep -n 'CMD=' /mnt/c/gt5boot/gen_payload_display_final.sh 2>/dev/null",
}

for title, cmd in sections.items():
    print("\n" + title)
    print("-" * len(title))
    print(run(cmd)[:8000])
