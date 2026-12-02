#!/bin/bash
# Make cpufreq=2 a real, smooth DVFS governor: fast up, slow down, higher floor.
set -euo pipefail
ROOT=/root/gt5pro-build/refs/HackiOS-Ace5
TARGETS=(
  "$ROOT/xnu-src/xnu-8796.121.2/bsd/dev/redwood_cpufreq.c"
  "$ROOT/xnu/files/bsd/dev/redwood_cpufreq.c"
)
STAMP=$(date +%Y%m%d-%H%M%S)

for F in "${TARGETS[@]}"; do
  cp -a "$F" "$F.bak.precpurtune.$STAMP"
  python3 - "$F" <<'PY'
import sys
p=sys.argv[1]
s=open(p).read()

old = """\t\t/* A high floor keeps touch and UI wakeups from feeling slow. */
\t\twant_percent = 55;
"""
new = """\t\t/* Keep enough clock for touch and UI wakeups; GPU work should
\t\t * not be held back by the CPU governor. */
\t\twant_percent = 65;
"""
assert s.count(old) == 1, ("floor anchor", s.count(old))
s = s.replace(old, new)

old = """static uint32_t governor_ms = 20;
"""
new = """static uint32_t governor_ms = 50;
static uint32_t idle_streak[EPSS_DOMAINS];
"""
assert s.count(old) == 1, ("governor_ms anchor", s.count(old))
s = s.replace(old, new)

old = """\t\t\trow = choose_row(domain, busy[domain]);
\t\t\tif (row != epss_current[domain]) {
\t\t\t\ttell("cpufreq: group %u busy %u%% -> row %u (%u MHz)\\n", domain,
\t\t\t\t    busy[domain], row, epss_lut[domain].khz[row] / 1000);
\t\t\t\tapply_index(domain, row);
\t\t\t}
"""
new = """\t\t\trow = choose_row(domain, busy[domain]);
\t\t\tif (row > epss_current[domain]) {
\t\t\t\t/* Load rises: move immediately. */
\t\t\t\tidle_streak[domain] = 0;
\t\t\t} else if (row < epss_current[domain]) {
\t\t\t\t/* Load falls: require five calm samples (with the
\t\t\t\t * default 50 ms period, 250 ms) before dropping a
\t\t\t\t * shared frequency domain. */
\t\t\t\tif (idle_streak[domain] < 5) {
\t\t\t\t\tidle_streak[domain]++;
\t\t\t\t\tcontinue;
\t\t\t\t}
\t\t\t} else {
\t\t\t\tidle_streak[domain] = 0;
\t\t\t}
\t\t\tif (row != epss_current[domain]) {
\t\t\t\ttell("cpufreq: group %u busy %u%% -> row %u (%u MHz)\\n", domain,
\t\t\t\t    busy[domain], row, epss_lut[domain].khz[row] / 1000);
\t\t\t\tapply_index(domain, row);
\t\t\t}
"""
assert s.count(old) == 1, ("governor anchor", s.count(old))
s = s.replace(old, new)

open(p,'w').write(s)
PY
  echo "PATCHED $F"
  sha256sum "$F"
done
echo "PATCH_DONE $STAMP"
