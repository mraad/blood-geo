#!/usr/bin/env bash
# Usage: parity/repair.sh [COUNT] [SEED]   Judges `repair` with GEOS 3.15.1: the shapes of the GEOS and JTS test files, and
# COUNT random pairs (default 90000): plain, with NaN and infinities, and with many vertices, a third each. Exits non-zero on a mismatch.
#
# It also counts where `is_valid` differs from GEOS, which rounds: `exact.sh` judges that. `repair.c` describes what a repair has to be. Needs what `relate.sh` built.
set -euo pipefail
cd "$(dirname "$0")/.."
export PATH=$HOME/.local/blood:$PATH
COUNT=${1:-90000} BLOCK=3000 GEOS=${GEOS:-$PWD/build/geos/install} CC=${CC:-clang}
export SEED=${2:-1} T=target/repair ORACLE=$PWD/target/relate/oracle
[ -x "$ORACLE" ] || { echo "run parity/relate.sh first: it builds the judge"; exit 2; }
rm -rf $T; mkdir -p $T
blood build parity.main -o $T/ours
"$CC" -O2 parity/repair.c -o $T/judge -I"$GEOS/include" -L"$GEOS/lib" -lgeos_c -lm -Wl,-rpath,"$GEOS/lib"

compare() { # NAME: judges $T/NAME.cases
	local f=$T/$1
	{ $T/ours valid < "$f.cases" > "$f.valid" && { $ORACLE compare-valid "$f.valid" < "$f.cases" || true; } &&
		$T/ours repair < "$f.cases" > "$f.repair" && $T/judge "$f.cases" "$f.repair"; } > "$f.log" 2>&1 || echo "FAILED $1" >> "$f.log"
}
block() { $ORACLE gen "$SEED" "$2" "$3" $1 > "$T/$1.$2.cases"; compare "$1.$2"; rm -f "$T/$1.$2".{cases,valid,repair}; }
export -f compare block

rc=0
# The judge: it has to notice a repair that is only half there. A bow tie and a square, then the half and the square.
python3 - $T <<'P'
import struct, sys
word = lambda *v: struct.pack(f'<{len(v)}Q', *v)
ring = lambda r: word(3, 1, len(r)) + b''.join(struct.pack('<2d', *p) for p in r)
tie, square, half = ([(0, 0), (2, 2), (2, 0), (0, 2), (0, 0)], [(0, 0), (2, 0), (2, 2), (0, 2), (0, 0)], [(0, 0), (1, 1), (0, 2), (0, 0)])
open(sys.argv[1] + '/planted.cases', 'wb').write(word(0) + ring(tie) + ring(square))
open(sys.argv[1] + '/planted.repair', 'wb').write(word(0) + ring(half) + word(0) + ring(square))
open(sys.argv[1] + '/refused.repair', 'wb').write(word(1, 2))
P
if $T/judge $T/planted.cases $T/refused.repair > "$T/refused.out"; then
    echo "FAILED: ordinary geometries cannot be refused"; exit 1
fi
grep -q '^mismatch 0 A: unexpected OutOfRange' "$T/refused.out"
grep -q '^mismatch 0 B: unexpected Unsettled' "$T/refused.out"
{ $T/judge $T/planted.cases $T/planted.repair || true; } | grep '^mismatch 0 A: another area' > /dev/null || { echo "FAILED: a planted error was not found"; rc=1; }
# A hole with a NaN, and a shell with a part that GEOS loses: the repair is right, and the judge has to see that without the NaN.
python3 - $T <<'P'
import struct, sys
word = lambda *v: struct.pack(f'<{len(v)}Q', *v)
ring = lambda r: word(len(r)) + b''.join(struct.pack('<2d', *p) for p in r)
shell = [(500000.1, 4649776.55), (500001.20999999996, 4649776.22), (500000.47, 4649776.33), (500001.57999999996, 4649776.22), (500000.83999999997, 4649776.33), (500000.1, 4649776.55)]
hole = [(500000.1, 4649776.33), (500000.47, 4649776.4399999995), (float('nan'), 4649776.55), (500001.20999999996, 4649776.4399999995), (500000.47, 4649776.55), (500000.1, 4649776.66), (500000.1, 4649776.33)]
square = [(0, 0), (2, 0), (2, 2), (0, 2), (0, 0)]
open(sys.argv[1] + '/nan.cases', 'wb').write(word(0, 3, 2) + ring(shell) + ring(hole) + word(3, 1) + ring(square))
# Seed 53101. Only the thin shell encloses area. The flat shell doubles back on itself.
thin = [(0.3333333333333333, 0.6666666666666666), (1.333333333333334, 2.3333333333333335),
        (0, 0.6666666666666666), (1.3333333333333324, 2.3333333333333317), (0.3333333333333333, 0.6666666666666666)]
flat = [(0, 2), (1, 2), (2, 2), (0, 2)]
hole = [(2, 0), (1, 0), (1, 0), (1.9999999999999996, 1.0000000000000002), (1, 0.3333333333333333), (2, 0)]
poly = lambda shell: word(3, 2) + ring(shell) + ring(hole)
open(sys.argv[1] + '/thin.cases', 'wb').write(word(0) + poly(thin) + poly(flat))
P
$T/ours repair < $T/nan.cases > $T/nan.repair
$T/judge $T/nan.cases $T/nan.repair > $T/nan.out || { cut -c1-600 $T/nan.out; echo "FAILED: a hole with a NaN"; rc=1; }

$T/ours repair < $T/thin.cases > $T/thin.repair
$T/judge $T/thin.cases $T/thin.repair > $T/thin.out || { cat $T/thin.out; exit 1; }
# Copy the first repair to the flat case. The judge must reject the extra area.
python3 - $T <<'P'
import struct, sys
data = open(sys.argv[1] + '/thin.repair', 'rb').read()
empty = struct.pack('<4Q', 0, 3, 1, 0)
if not data.endswith(empty): sys.exit("FAILED: a retraced shell kept an area")
open(sys.argv[1] + '/thin.wrong', 'wb').write(data[:-len(empty)] * 2)
P
{ $T/judge $T/thin.cases $T/thin.wrong || true; } | grep '^mismatch 0 B: another area' > /dev/null || { echo "FAILED: spurious outside hole"; exit 1; }

cat ../zenc-geo/tests/parity/cases/*.txt target/relate/suite.txt | $ORACLE read > $T/suite.cases 2> /dev/null
compare suite
for k in plain nonfinite dense; do for i in $(seq 0 $((COUNT / 3 / BLOCK - 1))); do echo $k $((i * BLOCK)) $BLOCK; done; done |
	xargs -P 8 -L 1 bash -c 'block "$1" "$2" "$3"' block
grep -hvE '^(valid|repair) ' $T/*.log | cut -c1-600 | head -40 || true
# "valid 3000 cases: 6000 match, 0 mismatch", "repair 6000 shapes: 4000 valid, .., widest difference 7.1e-13"
awk '/^valid [0-9]/ { s += $4; b += $6 } END { printf "is_valid: %d as in GEOS, %d different\n", s, b }' $T/*.log
awk '/^repair [0-9]/ { m = split($0, p, /[:,] /); for (i = 2; i < m; i++) { c = p[i]; sub(/ .*/, "", c); w = p[i]; sub(/^[0-9]+ /, "", w); if (!(w in t)) name[++k] = w; t[w] += c } }
	END { printf "repair:"; for (i = 1; i <= k; i++) printf " %d %s%s", t[name[i]], name[i], (i < k ? "," : "\n") }' $T/*.log
for k in valid repair; do [ "$(cat $T/*.log | grep -c "^$k [0-9]")" = $((COUNT / 3 / BLOCK * 3 + 1)) ] || { echo "FAILED: a block without a result of '$k'"; rc=1; }; done
! grep -q '^FAILED' $T/*.log || rc=1
[ $rc = 0 ] && echo "repair: ok" || echo "repair: FAILED"
exit $rc
