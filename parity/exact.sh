#!/usr/bin/env bash
# Usage: parity/exact.sh [COUNT] [SEED]   Judges the predicates and `is_valid` with exact arithmetic (exact.py): the pairs of the GEOS and JTS
# test files, COUNT random pairs (default 40000), and a hundredth of that with many vertices. Exits non-zero on one wrong answer.
# Needs what `relate.sh` built.
set -euo pipefail
cd "$(dirname "$0")/.."
export PATH=$HOME/.local/blood:$PATH
COUNT=${1:-40000} BLOCK=2000
export SEED=${2:-1} T=target/exact ORACLE=$PWD/target/relate/oracle JOBS=1 MAX_EDGES=400
[ -x "$ORACLE" ] || { echo "run parity/relate.sh first: it builds the source of the pairs"; exit 2; }
rm -rf $T; mkdir -p $T
python3 -I parity/exact.py test
blood build parity.main -o $T/ours

judge() { # NAME FROM COUNT: a block of `gen`, or of the test files
	local f=$T/$1.$2
	if [ "$1" = suite ]; then awk -v k="$2" 'NR % 40 == k' $T/suite.txt | $ORACLE read > "$f.cases" 2> /dev/null
	else $ORACLE gen "$SEED" "$2" "$3" "$1" > "$f.cases"; fi
	{ python3 -I parity/exact.py judge "$f.cases" $T/ours && $T/ours valid < "$f.cases" > "$f.valid" &&
		python3 -I parity/exact.py judge-valid "$f.cases" "$f.valid"; } > "$f.log" 2>&1 || echo "FAILED $1 $2" >> "$f.log"
	rm -f "$f.valid"
}
export -f judge
# Without the comments: they have no answer.
grep -hv '^#' ../zenc-geo/tests/parity/cases/*.txt target/relate/suite.txt > $T/suite.txt
{
	for k in $(seq 0 39); do echo suite "$k" 0; done
	for i in $(seq 0 $(((COUNT - 1) / BLOCK))); do echo plain $((i * BLOCK)) $BLOCK; done
	for i in $(seq 0 $(((COUNT / 100 - 1) / 40))); do echo dense $((i * 40)) 40; done
} | xargs -P 10 -L 1 bash -c 'judge "$1" "$2" "$3"' judge
grep -hE '^FAILED|^  case' $T/*.log | cut -c1-400 | head -20 || true
awk '/ pairs judged/ { n += $1 } / wrong in / { for (i = 1; i < NF; i++) if ($i == "in") w += $(i + 1) } /^validity/ { v += $2; b += $4 }
	END { printf "exact: %d pairs, %d wrong; validity: %d shapes, %d wrong\n", n, w, v, b; exit !n || w || b }' $T/*.log && ! grep -q '^FAILED' $T/*.log
