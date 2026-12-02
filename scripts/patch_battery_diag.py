#!/usr/bin/env python3
"""Add live-battery diagnostics: loader raw every 6 polls (~30s), kernel logs loader polls."""
loader = "/root/gt5pro-build/refs/HackiOS-Ace5/xnuloader/loader.c"
krn = "/root/gt5pro-build/refs/HackiOS-Ace5/xnu-src/xnu-8796.121.2/bsd/dev/redwood_battery.c"

# --- loader: print raw every 6 polls (was: polls<3 || polls%60==0) ---
s = open(loader).read()
old = "if (charger_shared.polls < 3 || (charger_shared.polls % 60) == 0) {"
new = "if (charger_shared.polls < 3 || (charger_shared.polls % 6) == 0) {"
assert old in s, "loader raw gate not found"
s = s.replace(old, new, 1)
# remove the UFS-idle gate entirely so poll always runs while kernel is up
old2 = ("if (charger_enabled && seconds_since(last_battery) >= 5 &&\n"
        "\t\t    (!hc_known || hc_rd(HC_UTRLDBR) == 0)) {")
new2 = "if (charger_enabled && seconds_since(last_battery) >= 5) {"
assert old2 in s, "loader poll gate not found"
s = s.replace(old2, new2, 1)
open(loader, "w").write(s)
print("loader: raw gate -> %%6, poll gate removed")
# NOTE: kernel left untouched to avoid a kernel rebuild; loader raw lines alone
#       now show polls growth + soc_word, which is enough to diagnose.
