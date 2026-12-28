#!/usr/bin/env bash
# Usage: bench/linux.sh ROUNDS PASSES PIN [THREADS...]   Times Blood, Zen C and GEOS on Linux, and prints CSV rows in the format of
# target/bench/times.csv. PIN is a command that keeps a program on one core, for example "taskset -c 2". The rows with threads aren't pinned.
# It needs what docker/Dockerfile installs, and the C code of the Zen C programs, because zc has no Linux build here. Make that on the Mac:
#   mkdir -p build/zc && cd build/zc && cp ../../../zenc-geo/minmax.h .
#   for p in relate batch; do ../../../zenc/zc transpile ../../../zenc-geo/bench-$p.zc -o bench-$p.c; done
#   sed -i '' 's#"/.*/minmax.h"#"minmax.h"#' *.c
set -euo pipefail
cd "$(dirname "$0")/.."
rounds=$1 passes=$2 pin=$3; shift 3
T=build/zc D=../zenc-geo/data/relate
blood build bench.main -o $T/blood >&2
for p in relate batch; do ${CC:-gcc} -O3 -ffp-contract=off -w $T/bench-$p.c -o $T/zenc-$p -I"$GEOS/include" -L"$GEOS/lib" -lgeos_c -lm -pthread; done
for _ in $(seq "$rounds"); do
	for v in 10 100 1000 10000; do
		for run in "$T/blood" "$T/zenc-relate zenc" "$T/zenc-relate geos"; do $pin $run $D/$v.bin "$passes"; done
	done
	for t in "$@"; do
		BLOOD_THREADS=$t $T/blood $D/100.bin "$passes" 100000
		$T/zenc-batch $D/100.bin 100000 "$passes" "$t" | awk -F, -v OFS=, '{ print $1, "threads-" $5, $2, $3, $4, $6, $7, $8 }'
	done
done
