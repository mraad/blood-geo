#!/usr/bin/env bash
# Usage: parity/relate.sh [COUNT] [SEED]   Counts where the predicates differ from GEOS 3.15.1: all pairs of the GEOS and JTS test files, and
# random pairs: COUNT (default 200000), half of that with NaN and infinities, and a twentieth with many vertices.
# Each pair is 42 results: 10 predicates, the matrix and 10 patterns, for (A, B) and (B, A).
# GEOS is not the judge: it has wrong answers, and then `geo` differs on purpose (docs/known.md). `exact.sh` decides who is right.
# So this exits non-zero only if the comparison itself doesn't work.
#
# GEOS is built once from zenc-geo's copy of its source, with g++: where two items are equal, its results depend on the sort of
# the C++ library, and the reference is Linux (see zenc-geo/tests/parity/known.md). The judge is that of rattle-geo.
# Both folders are only read.
set -euo pipefail
cd "$(dirname "$0")/.."
export PATH=$HOME/.local/blood:$PATH
COUNT=${1:-200000} SEED=${2:-1} SHARDS=6 ZENC=../zenc-geo RATTLE=../rattle-geo T=target/relate
CC=${CC:-/opt/homebrew/bin/gcc-16} CXX=${CXX:-/opt/homebrew/bin/g++-16}

# GEOS: where a GEOS 3.15.1 that g++ has built is installed.
G=$PWD/build/geos
if [ -z "${GEOS:-}" ] && [ ! -e "$G/.complete" ]; then
	echo "building GEOS, about a minute"
	mkdir -p "$G"
	cmake -S $ZENC/data/suite/geos-355bdf141fbe22ba87d80c8324fc23213bfe7bcd -B "$G/build" -DCMAKE_BUILD_TYPE=Release \
		-DCMAKE_C_COMPILER="$CC" -DCMAKE_CXX_COMPILER="$CXX" -DCMAKE_CXX_FLAGS=-ffp-contract=off -DBUILD_TESTING=OFF \
		-DBUILD_GEOSOP=OFF -DCMAKE_INSTALL_PREFIX="$G/install" -DCMAKE_INSTALL_LIBDIR=lib > "$G/log" 2>&1
	cmake --build "$G/build" -j 10 --target install >> "$G/log" 2>&1
	touch "$G/.complete"
fi
GEOS=${GEOS:-$G/install}
[ "$("$GEOS/bin/geos-config" --version)" = 3.15.1 ]

rm -rf $T; mkdir -p $T/cases
blood build parity.main -o $T/ours
# A copy, because the driver writes the mismatches next to itself.
cp $RATTLE/parity/{oracle.c,floating.cpp,parity.py} $T/
# A difference is expected, so it isn't made smaller: that takes minutes for a large case.
sed -i.old 's/^REDUCE = 5 /REDUCE = 0 /' $T/parity.py
grep -q '^REDUCE = 0 ' $T/parity.py
# A crash or a hang of ours is an error, not one more difference.
sed -i.old 's/^            out += struct.pack("<I", fault) \* NRESULTS$/            sys.exit(f"FAILED: ended with {status} at case {done} of a block (None: too slow)")/' $T/parity.py
grep -q 'FAILED: ended with' $T/parity.py
"$CC" -c -O2 -std=gnu11 -ffp-contract=off -I"$GEOS/include" $T/oracle.c -o $T/oracle.o
"$CXX" -O2 -std=c++17 -ffp-contract=off -DUSE_UNSTABLE_GEOS_CPP_API -I"$GEOS/include" $T/floating.cpp $T/oracle.o \
	-o $T/oracle -L"$GEOS/lib" -lgeos_c -lgeos -lm -pthread -Wl,-rpath,"$GEOS/lib"
python3 -I $RATTLE/parity/xml2cases.py $ZENC/data/suite/geos-* $ZENC/data/suite/jts-* > $T/suite.txt
cat $ZENC/tests/parity/cases/*.txt $T/suite.txt | awk -v n=$SHARDS -v t=$T '{ print > (t "/part" NR % n ".txt") }'

export ORACLE=$PWD/$T/oracle SUBJECT=${SUBJECT:-$PWD/$T/ours} TIMEOUT=600
rc=0
# The comparison itself: one changed answer has to be found.
$ORACLE gen "$SEED" 0 100 > $T/few.cases
$ORACLE run < $T/few.cases > $T/few.geos
python3 -c 'import sys; b = bytearray(open(sys.argv[1], "rb").read()); b[168 * 50] ^= 1; open(sys.argv[2], "wb").write(b)' $T/few.geos $T/few.planted
$ORACLE compare $T/few.geos $T/few.geos | grep -q '^counts 100 [0-9]* 0 ' || { echo "FAILED: GEOS differs from itself"; rc=1; }
$ORACLE compare $T/few.geos $T/few.planted | grep -q '^counts 100 [0-9]* 1 ' || { echo "FAILED: a planted error was not found"; rc=1; }

jobs=()
for k in $(seq 0 $((SHARDS - 1))); do python3 $T/parity.py suite $T/part"$k".txt > $T/part"$k".out 2>&1 & jobs+=($!); done
fuzz() { python3 $T/parity.py fuzz "$@" > $T/fuzz.out 2>&1 || true; grep "^fuzz" $T/fuzz.out || { tail -5 $T/fuzz.out; rc=1; }; }
fuzz "$COUNT" "$SEED"
fuzz $((COUNT / 2)) "$SEED" nonfinite
fuzz $((COUNT / 20)) "$SEED" dense
for j in "${jobs[@]}"; do wait "$j" || true; done
[ "$(cat $T/part*.out | grep -c '^suite:')" = $SHARDS ] || { grep -h FAILED $T/part*.out || true; rc=1; }
# "suite: 700 cases, 29400 match, 0 mismatch, .."
awk '/^suite:/ { for (i = 2; i < NF; i += 2) { sub(",", "", $(i + 1)); n[i] += $i; name[i] = $(i + 1) }; m = NF } /^suite:/ { parts++ }
	END { printf "suite, %d parts:", parts; for (i = 2; i < m; i += 2) printf " %d %s", n[i], name[i]; print "" }' $T/part*.out
[ $rc = 0 ] && echo "relate: ok" || echo "relate: FAILED"
exit $rc
