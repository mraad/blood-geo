#!/usr/bin/env bash
# Usage: ./smoke.sh   Runs the feasibility checks A to F, in about 75 seconds. TIMES=0 leaves out C, D and E: 10 seconds.
# Needs Blood 0.0.25, GEOS 3.15.1, and ../zenc-geo and ../rattle-geo (read only).
# CASES sets the number of parity cases (default 10000000), SEED their seed.
set -euo pipefail
cd "$(dirname "$0")"
export PATH=$HOME/.local/blood:$PATH
CASES=${CASES:-10000000} SEED=${SEED:-1} SHARDS=10
DATA=../zenc-geo/data/10000 ZENC=../zenc-geo/bench-zenc
[ "$(geos-config --version)" = 3.15.1 ] || { echo "smoke.sh: needs GEOS 3.15.1" >&2; exit 2; }
rm -rf target; mkdir target
bad=0
say() { echo "$1: $2"; case $2 in FAIL*) bad=1 ;; esac; }

# A, with F as the unit tests about bad WKB.
if blood check && blood lint && blood test && blood build smoke.main -o target/smoke &&
	blood build smoke.main --dev -o target/smoke-dev; then say A "ok: check, lint, test, two builds"; else say A FAIL; exit 1; fi
if blood test -k WKB geo; then say F "ok: bad WKB gives errors"; else say F FAIL; fi

# B: signs against GEOS, with exact integers as the judge (parity/signs.py), in shards at the same time.
c++ -O2 -std=c++17 -ffp-contract=off -DUSE_UNSTABLE_GEOS_CPP_API $(geos-config --cflags) \
	../rattle-geo/parity/primitives.cpp -o target/primitives -L"$(geos-config --prefix)/lib" -lgeos
shard() {
	local at=target/shard$1 n=$((CASES / SHARDS)) s
	target/primitives gen "$SEED" $(($1 * n)) "$n" > "$at.cases"
	target/primitives run < "$at.cases" > "$at.geos"
	[ "$(wc -c < "$at.geos")" -eq $((n * 64)) ]
	for s in smoke smoke-dev; do target/$s primitives < "$at.cases" > "$at.$s"; done
	cmp "$at.smoke" "$at.smoke-dev"
	python3 -I parity/signs.py "$at.cases" "$at.smoke" "$at.geos" > "$at.log" || { cat "$at.log"; return 1; }
	[ "$1" = 0 ] || rm "$at".cases "$at".geos "$at".smoke*
}
jobs=() failed=0
for k in $(seq 0 $((SHARDS - 1))); do shard "$k" & jobs+=($!); done
for j in "${jobs[@]}"; do wait "$j" || failed=1; done
if [ $failed = 0 ]; then say B "ok: $CASES cases, each difference from GEOS is exact, release and dev are equal"; else say B "FAIL: a wrong sign"; fi
# The comparison itself: one flipped bit has to be found.
if [ -f target/shard0.smoke ]; then
	python3 - <<'P'
b = bytearray(open('target/shard0.smoke', 'rb').read()); b[len(b) // 128 * 64] ^= 1  # the sign of a case
open('target/flipped', 'wb').write(b)
P
	if python3 -I parity/signs.py target/shard0.cases target/flipped target/shard0.geos > /dev/null; then say B "FAIL: a flipped bit was not found"; else say B "ok: a flipped bit is found"; fi
fi
for s in smoke smoke-dev; do
	otool -tv target/$s > target/asm
	fused=$(grep -cE 'fn?m(add|sub)|fml[as]' target/asm || true) products=$(grep -c 'fmul' target/asm || true)
	if [ "$fused" = 0 ] && [ "$products" -gt 0 ]; then say B "ok: $s has $products products, 0 fused"; else say B "FAIL: $s has $fused fused, $products products"; fi
done

[ "${TIMES:-1}" = 1 ] || exit $bad
# C, D, E: times, one program at a time. The GEOS programs are slow, so they get 5 passes and not 10.
for _ in 1 2 3; do
	target/smoke native $DATA 10; $ZENC native $DATA 10
	target/smoke geos $DATA 5; $ZENC geos $DATA 5
	for t in 1 4 16; do BLOOD_THREADS=$t target/smoke threads $DATA 10; done
done > target/times.csv
python3 - <<'P' || bad=1
import collections, statistics, sys
rows = collections.defaultdict(list)
for line in open('target/times.csv'):
    imp, op, n, med, low, value = line.strip().split(',')
    rows[imp, op].append((float(med), float(value)))
ms = {k: statistics.median(m for m, _ in v) for k, v in rows.items()}
bad = False
for (imp, op), v in rows.items():
    ref = rows['zenc-geos', op][0][1]
    if any(not abs(x - ref) <= 1e-9 * abs(ref) for _, x in v):
        print(f'C: FAIL: checksum of {imp} {op}'); bad = True
for check, imp, base, limit in ('C', 'blood-native', 'zenc-native', 2), ('D', 'blood-geos', 'zenc-geos', 1.05):
    for (i, op) in rows:
        if i == imp:
            r = ms[i, op] / ms[base, op]
            print(f'{check}: {"ok" if r <= limit else "SLOW"}: {op} {ms[i, op]:.3f} ms, {base} {ms[base, op]:.3f} ms, {r:.2f}x')
one = ms['blood-threads-1', 'pip']
for (i, op) in rows:
    if i.startswith('blood-threads'): print(f'E: {i} {ms[i, op]:.2f} ms, {one / ms[i, op]:.1f}x')
sys.exit(bad)
P
exit $bad
