#!/bin/bash
# Fix GT5 Pro (2S dual-cell) battery data in xnuloader:
#  - QcomChargerDxe reports SOC in 10% steps on giulia (100% -> 10)
#  - raw VBatt is the 2S pack voltage (~8.8 V), while Android reports the
#    per-cell voltage (~4.4 V); normalize to the Android/iOS convention.
set -euo pipefail
SRC=/root/gt5pro-build/refs/HackiOS-Ace5/xnuloader/loader.c
cp -a "$SRC" "$SRC.bak.dualcell.$(date +%s)"
python3 - "$SRC" <<'PY'
import sys
p = sys.argv[1]
s = open(p).read()

def rep(old, new):
    global s
    if old not in s:
        raise SystemExit('ERROR: anchor not found:\n' + old[:200])
    s = s.replace(old, new, 1)

rep('#define LOADER_BATTERY_SOC_ESTIMATED    (1u << 5)\n',
    '#define LOADER_BATTERY_SOC_ESTIMATED    (1u << 5)\n'
    '#define LOADER_BATTERY_2S               (1u << 6)\n')

rep('''	uint32_t action = 0xffffffffu, flags = 0, voltage = 0;
	uint8_t present = 0, plugged = 0;
	efi_status s;
	int have_soc = 0, have_voltage = 0;
''', '''	uint32_t action = 0xffffffffu, flags = 0, voltage = 0, raw_voltage = 0;
	uint8_t present = 0, plugged = 0;
	efi_status s;
	int have_soc = 0, have_voltage = 0, cell_count = 1, cell_voltage_mv = 0;
	int soc_raw = 0, soc_percent = 0;
''')

rep('''		s = CHARGER_EX->get_battery_voltage(&voltage);
		if (!EFI_ERROR(s) && voltage >= 2500 && voltage <= 5000) {
			have_voltage = 1;
			flags |= LOADER_BATTERY_VOLTAGE_VALID;
			charger_shared.voltage_mv = (int32_t)voltage;
		}
''', '''		s = CHARGER_EX->get_battery_voltage(&voltage);
		if (!EFI_ERROR(s) && voltage >= 2500 && voltage <= 10000) {
			raw_voltage = voltage;
			cell_count = voltage > 5500 ? 2 : 1;
			cell_voltage_mv = (int)(voltage / (uint32_t)cell_count);
			have_voltage = 1;
			flags |= LOADER_BATTERY_VOLTAGE_VALID;
			if (cell_count == 2) flags |= LOADER_BATTERY_2S;
			charger_shared.voltage_mv = cell_voltage_mv;
		}
''')

rep('''			if (status.battery_voltage_mv >= 2500 && status.battery_voltage_mv <= 5000) {
				charger_shared.voltage_mv = status.battery_voltage_mv;
				have_voltage = 1;
				flags |= LOADER_BATTERY_VOLTAGE_VALID;
			}
''', '''			if (status.battery_voltage_mv >= 2500 && status.battery_voltage_mv <= 10000) {
				raw_voltage = (uint32_t)status.battery_voltage_mv;
				cell_count = raw_voltage > 5500 ? 2 : 1;
				cell_voltage_mv = (int)(raw_voltage / (uint32_t)cell_count);
				charger_shared.voltage_mv = cell_voltage_mv;
				have_voltage = 1;
				flags |= LOADER_BATTERY_VOLTAGE_VALID;
				if (cell_count == 2) flags |= LOADER_BATTERY_2S;
			}
''')

rep('''			if (status.state_of_charge >= 0 && status.state_of_charge <= 100) {
				int vmv = have_voltage ? charger_shared.voltage_mv : 0;
				if (status.state_of_charge < 5 && vmv > 3600) {
					/* fuel gauge not settled; leave it to the voltage fallback */
				} else {
					charger_shared.soc_percent = status.state_of_charge;
					have_soc = 1;
					flags |= LOADER_BATTERY_VALID;
				}
			}
''', '''			soc_raw = status.state_of_charge;
#ifdef HACKIOS_GIULIA
			/* QcomChargerDxe on GT5 Pro returns SOC in 10% steps: 100 -> 10. */
			soc_percent = (soc_raw >= 0 && soc_raw <= 10) ? soc_raw * 10 : soc_raw;
#else
			soc_percent = soc_raw;
#endif
			if (soc_percent < 0) soc_percent = 0;
			if (soc_percent > 100) soc_percent = 100;
			if (soc_percent >= 0 && soc_percent <= 100) {
				int vmv = have_voltage ? charger_shared.voltage_mv : 0;
				if (soc_percent < 5 && vmv > 3600) {
					/* fuel gauge not settled; leave it to the voltage fallback */
				} else {
					charger_shared.soc_percent = soc_percent;
					have_soc = 1;
					flags |= LOADER_BATTERY_VALID;
				}
			}
''')

rep('''	charger_shared.flags = flags;
	charger_shared.polls++;
''', '''	charger_shared.flags = flags;
	charger_shared.polls++;
	if (charger_shared.polls < 3 || (charger_shared.polls % 60) == 0) {
		print("battery raw: soc_word=%d I=%d Vraw=%d T=%d action=%d cells=%d Vcell=%d flags=%x\\n",
		    (uint64_t)(int64_t)soc_raw, (uint64_t)(int64_t)charger_shared.current_ma,
		    (uint64_t)(int64_t)raw_voltage, (uint64_t)(int64_t)charger_shared.temperature_c,
		    (uint64_t)charger_shared.charger_action, (uint64_t)(int64_t)cell_count,
		    (uint64_t)(int64_t)cell_voltage_mv, (uint64_t)flags);
	}
''')

open(p, 'w').write(s)
print('patched', p)
PY
echo '=== 校验关键改动 ==='
grep -n -E 'LOADER_BATTERY_2S|SOC in 10% steps|Vraw|voltage <= 10000' "$SRC"
echo DUALCELL_FIX_OK
