#!/bin/bash
# Make the xnuloader (battery=1) path also feed the iOS IOPMPowerSource,
# so battery UI (status bar / lock screen / Settings > Battery) shows real data.
# Previously only the adsp=1 battmgr path called RedwoodBatteryReport().
set -euo pipefail
SRC=/root/gt5pro-build/refs/HackiOS-Ace5/xnu-src/xnu-8796.121.2/bsd/dev/redwood_battery.c
cp -a "$SRC" "$SRC.bak.beforepwr.$(date +%s)"
python3 - "$SRC" <<'PY'
import sys
p = sys.argv[1]
s = open(p).read()

old = '''	battery_charger_action = (int)sample.charger_action;
	battery_updates++;
}

/*
 * What the audio DSP's battery manager says'''
new = '''	battery_charger_action = (int)sample.charger_action;
	battery_updates++;

	/* Feed the iOS power source as well, as the adsp=1 path does. The loader
	 * cache has everything powerd needs; the fuel-gauge capacities that only
	 * the DSP knows (uAh, cycles) are left at zero and simply not published. */
	{
		struct redwood_battery_state bs;
		memset(&bs, 0, sizeof(bs));
		bs.size = sizeof(bs);
		bs.percent_hundredths = battery_soc_percent * 100;
		bs.voltage_uv = battery_voltage_mv * 1000;
		bs.current_ma = battery_current_ma;
		bs.current_ua = battery_current_ma * 1000;
		bs.temperature_hundredths = battery_temperature_c * 100;
		bs.present = battery_present;
		bs.external = battery_charger_present;
		bs.status = (battery_charging) ? 1 : (battery_charger_present ? 4 : 2);
		redwood_battery_report(&bs);
	}
}

/*
 * What the audio DSP's battery manager says'''
if old not in s:
    raise SystemExit('ERROR: anchor for battery_poll tail not found')
s = s.replace(old, new, 1)

# redwood_battery_report is declared after battery_poll; add a forward decl before it.
anchor = '''static void
battery_poll(void)
{'''
fwd = '''struct redwood_battery_state;                       /* from sys/redwood_input.h */
extern void redwood_battery_report(const struct redwood_battery_state *b);

static void
battery_poll(void)
{'''
if anchor not in s:
    raise SystemExit('ERROR: anchor for battery_poll not found')
s = s.replace(anchor, fwd, 1)
open(p,'w').write(s)
print('patched', p)
PY
echo "=== 校验补丁 ==="
grep -n -A22 "Feed the iOS power source" "$SRC" | head -30
echo BATTERY_PWR_PATCH_OK
