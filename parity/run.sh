#!/usr/bin/env bash
# Usage: parity/run.sh [COUNT] [SEED]   Compares geo.Geom.from_wkb with GEOS 3.15.1, bit for bit: the geometries of the
# GEOS and JTS test files, and COUNT (default 5000000) randomly damaged records. Exits non-zero on a mismatch.
# The test files come from ../zenc-geo/data/suite (read only).
set -euo pipefail
cd "$(dirname "$0")/.."
export PATH=$HOME/.local/blood:$PATH
COUNT=${1:-5000000} SEED=${2:-1} SHARDS=10 ZENC=../zenc-geo T=target/parity
rm -rf $T; mkdir -p $T
blood build parity.main -o $T/ours
cc -O2 -Wall -Wextra -Werror $(geos-config --cflags) parity/wkb.c -o $T/wkb $(geos-config --clibs) -lm
# The converter leaves out large cases, for a check of every segment pair. That doesn't matter here.
sed 's/^MAX_TEXT = .*/MAX_TEXT = 10**9/' $ZENC/tests/parity/xml2cases.py > $T/xml2cases.py
grep -q '^MAX_TEXT = 10\*\*9$' $T/xml2cases.py
python3 -I $T/xml2cases.py $ZENC/data/suite/geos-* $ZENC/data/suite/jts-* > $T/suite.txt
cat $ZENC/tests/parity/cases/*.txt $T/suite.txt | $T/wkb suite > $T/suite.wkb

check() { $T/ours < "$1.wkb" > "$1.ours" && $T/wkb compare "$1.ours" < "$1.wkb" > "$1.report"; }
rc=0
check $T/suite || rc=1
cat $T/suite.report
cat $ZENC/tests/parity/cases/*.txt $T/suite.txt | $T/wkb suite be > $T/big.wkb
check $T/big || rc=1
cat $T/big.report
# Rejection of an unsupported type is allowed. Both orders must decode the same records.
cmp $T/suite.ours $T/big.ours
# The comparison itself: one changed bit has to be found.
if $T/wkb compare $T/suite.ours planted < $T/suite.wkb > $T/planted.report; then echo "FAILED: a planted error was not found"; rc=1; fi

part() {
	local at=$T/damage$1 n=$((COUNT / SHARDS))
	$T/wkb damage "$SEED" $(($1 * n)) "$n" < $T/suite.wkb > "$at.wkb"
	check "$at"
	rm "$at.wkb" "$at.ours"
}
jobs=()
for k in $(seq 0 $((SHARDS - 1))); do part "$k" & jobs+=($!); done
for j in "${jobs[@]}"; do wait "$j" || rc=1; done
cat $T/damage*.report
[ $rc = 0 ] && echo "parity: ok" || echo "parity: FAILED"
exit $rc
