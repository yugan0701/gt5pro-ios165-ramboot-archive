#!/usr/bin/env python3
"""Finalize: keep the poll-gate fix, restore normal raw print cadence."""
loader = "/root/gt5pro-build/refs/HackiOS-Ace5/xnuloader/loader.c"
s = open(loader).read()
old = "if (charger_shared.polls < 3 || (charger_shared.polls % 6) == 0) {"
new = "if (charger_shared.polls < 3 || (charger_shared.polls % 60) == 0) {"
assert old in s, "diag raw gate not found"
s = s.replace(old, new, 1)
# poll gate must stay removed
assert "if (charger_enabled && seconds_since(last_battery) >= 5) {" in s, "poll gate must stay removed"
open(loader, "w").write(s)
print("finalized: raw cadence back to %60, poll gate stays removed")
