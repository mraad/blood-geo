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

judge() { # NAME FROM COUNT [PROGRAM]: a block of `gen`, or of the test files
	set -o pipefail
	local f=$T/$1.$2 program=${4:-$T/ours}
	{
		if [ "$1" = suite ]; then awk -v k="$2" 'NR % 40 == k' $T/suite.txt | $ORACLE read > "$f.cases" 2> /dev/null
		else $ORACLE gen "$SEED" "$2" "$3" "$1" > "$f.cases"; fi
	} || { echo "FAILED to read $1 $2" > "$f.log"; return 0; }
	python3 -I parity/exact.py judge "$f.cases" "$program" > "$f.log" 2>&1 || echo "FAILED $1 $2" >> "$f.log"
	{ "$program" valid < "$f.cases" > "$f.valid" && python3 -I parity/exact.py judge-valid "$f.cases" "$f.valid"; } >> "$f.log" 2>&1 ||
		echo "FAILED validity $1 $2" >> "$f.log"
	rm -f "$f.valid"
}
# Prints the counts of all logs. False if an answer is wrong or a block failed.
total() {
	awk '/ pairs judged/ { n += $1 } / wrong in / { for (i = 1; i < NF; i++) if ($i == "in") w += $(i + 1) } /^validity/ { v += $2; b += $4 } /^FAILED/ { f = 1 }
		END { printf "exact: %d pairs, %d wrong; validity: %d shapes, %d wrong\n", n, w, v, b; exit !n || !v || w || b || f }' $T/*.log
}
export -f judge
# The judge itself: it has to find changed answers, and the total has to count them.
printf '#!/bin/sh\n"%s" "$@" | LC_ALL=C tr "\\000\\001" "\\001\\000"\n' "$PWD/$T/ours" > $T/planted
chmod +x $T/planted
judge plain 0 100 $T/planted
planted=$(total) && { echo "FAILED: planted errors were not found"; exit 1; }
[[ $planted =~ ' pairs, '[1-9][0-9]*' wrong; validity: '[0-9]+' shapes, '[1-9] ]] || { echo "FAILED: planted errors were not counted: $planted"; exit 1; }
rm $T/plain.0.*
# Without the comments: they have no answer.
grep -hv '^#' ../zenc-geo/tests/parity/cases/*.txt target/relate/suite.txt > $T/suite.txt
{
	for k in $(seq 0 39); do echo suite "$k" 0; done
	for i in $(seq 0 $(((COUNT - 1) / BLOCK))); do echo plain $((i * BLOCK)) $BLOCK; done
	for i in $(seq 0 $(((COUNT / 100 - 1) / 40))); do echo dense $((i * 40)) 40; done
} | xargs -P 10 -L 1 bash -c 'judge "$1" "$2" "$3"' judge
grep -hE '^FAILED|^  case' $T/*.log | cut -c1-400 | head -20 || true
total
