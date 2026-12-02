#!/bin/bash
# Add post-write frequency logging and per-domain governor diagnostics.
set -euo pipefail
ROOT=/root/gt5pro-build/refs/HackiOS-Ace5
TARGETS=(
  "$ROOT/xnu-src/xnu-8796.121.2/bsd/dev/redwood_cpufreq.c"
  "$ROOT/xnu/files/bsd/dev/redwood_cpufreq.c"
)
STAMP=$(date +%Y%m%d-%H%M%S)

for F in "${TARGETS[@]}"; do
  cp -a "$F" "$F.bak.precpuflog.$STAMP"
  python3 - "$F" <<'PY'
import sys
p=sys.argv[1]
s=open(p).read()

old = """\tepss_current[domain] = row;
}
"""
new = """\tepss_current[domain] = row;
\ttell("cpufreq: group %u now row %u (%u MHz)%s\\n", domain, row, lut->khz[row] / 1000,
\t    epss_per_core[domain] ? " [per-core]" : "");
}
"""
assert s.count(old) == 1, ("apply_index anchor", s.count(old))
s = s.replace(old, new)

old = """\t\t\tif (row != epss_current[domain]) {
\t\t\t\tapply_index(domain, row);
\t\t\t}
"""
new = """\t\t\tif (row != epss_current[domain]) {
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
