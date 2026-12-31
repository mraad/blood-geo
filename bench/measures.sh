#!/usr/bin/env bash
# Usage: bench/measures.sh [passes]. CSV times in milliseconds per call, after two warmups.
set -euo pipefail
cd "$(dirname "$0")/.."
export PATH=$HOME/.local/blood:$PATH
mkdir -p target
blood build smoke.main -o target/measures >&2
python3 - "${1:-7}" <<'PY'
import csv, math, subprocess, sys

rows = []
for size in (32, 512, 4096):
    data = subprocess.check_output(["target/measures", "measures", str(size), sys.argv[1]], text=True)
    pairs = {}
    for row in csv.reader(data.splitlines()):
        engine, op, n, median, low, value = row
        if int(n) != size or not 0 <= float(low) <= float(median) < math.inf or not math.isfinite(float(value)):
            sys.exit(f"invalid measurement {row}")
        pair = pairs.setdefault(op, {})
        if engine in pair:
            sys.exit(f"duplicate measurement {row}")
        pair[engine] = float(value)
        rows.append(row)
    if len(pairs) != 9:
        sys.exit(f"missing operation for {size} samples")
    for name, pair in pairs.items():
        if pair.keys() != {"blood", "geos"} or not math.isclose(pair["blood"], pair["geos"], rel_tol=1e-10, abs_tol=1e-10):
            sys.exit(f"{name} at {size} samples disagrees {pair}")
out = csv.writer(sys.stdout, lineterminator="\n")
out.writerow(["engine", "operation", "samples", "median_ms", "minimum_ms", "checksum"])
out.writerows(rows)
PY
