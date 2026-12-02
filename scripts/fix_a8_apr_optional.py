#!/usr/bin/env python3
# A8 fix: battmgr (battery telemetry) travels over QRTR/GLINK, which step 10
# already brings up. Step 11 is APR *audio* services; on GT5 Pro the DSP never
# opens apr_audio_svc, so step_apr() fails, run_steps stops at 10, steps_over
# shuts the DSP down, and battmgr_start() is never called (SOC stays -1).
# When battmgr=2 (battery-only), treat APR as optional so the full chain
# completes, keep=true holds the DSP up, and battmgr_start() runs.
import sys, shutil, time
SRC = "/root/gt5pro-build/refs/HackiOS-Ace5/xnu-src/xnu-8796.121.2/bsd/dev/redwood_adsp.c"
s = open(SRC, encoding="utf-8").read()

old = '''	uint32_t wait_seconds = 10, asked = 0, state = 0;
	uint64_t began = now_us();

	PE_parse_boot_argn("adsp_apr_wait", &wait_seconds, sizeof(wait_seconds));'''
new = '''	uint32_t wait_seconds = 10, asked = 0, state = 0, battmgr_only = 0;
	uint64_t began = now_us();

	PE_parse_boot_argn("battmgr", &battmgr_only, sizeof(battmgr_only));
	if (battmgr_only == 2) {
		/* A8: battery telemetry uses QRTR (step 10), not APR audio. APR is optional here. */
		tell("adsp: %u: battmgr=2: APR audio services are optional; the DSP stays up for the battery service\\n", step);
		audio_up = false;
		return true;
	}
	PE_parse_boot_argn("adsp_apr_wait", &wait_seconds, sizeof(wait_seconds));'''

n = s.count(old)
if n != 1:
    print("FAIL: expected 1 step_apr header, found %d" % n); sys.exit(1)
bak = SRC + ".pre-a8." + str(int(time.time()))
shutil.copy2(SRC, bak)
s = s.replace(old, new, 1)
open(SRC, "w", encoding="utf-8").write(s)
print("PATCHED A8 APR optional for battmgr=2, backup=%s" % bak)
