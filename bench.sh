#!/usr/bin/env bash
# Usage: bench.sh [ROUNDS] [PASSES]   Times the predicates (default: 1 round of 3 passes, about 2 minutes) against Zen C, GEOS and
# Rust `geo`, on the data of zenc-geo. The programs take turns. Prints Markdown tables with the smallest time in ms, and writes
# target/bench/times.csv. Exits non-zero if Blood, Zen C and GEOS give different checksums.
# THREADS="1 4 8 12" sets the numbers of threads. ../zenc and ../zenc-geo are only read.
set -euo pipefail
cd "$(dirname "$0")"
export PATH=$HOME/.local/blood:$PATH
rounds=${1:-1} passes=${2:-3} THREADS=${THREADS:-1 4 8 12}
ZENC=$PWD/../zenc-geo ZC=$PWD/../zenc/zc T=$PWD/target/bench
mkdir -p "$T"
blood build bench.main -o "$T/blood" >&2
(
	# zc writes its C file into the current folder.
	cd "$T"
	for p in relate batch; do
		# shellcheck disable=SC2046
		"$ZC" build "$ZENC/bench-$p.zc" --release -q $(geos-config --cflags) $(geos-config --clibs) -o "$T/zenc-$p"
	done
)
cargo build --release -q --locked --manifest-path "$ZENC/bench-relate/Cargo.toml" --target-dir "$T/rust"
rust=$T/rust/release/bench-relate-rs

: > "$T/times.csv"
for _ in $(seq "$rounds"); do
	for v in 10 100 1000 10000; do
		f=$ZENC/data/relate/$v.bin
		for run in "$T/blood" "$T/zenc-relate zenc" "$T/zenc-relate geos" "$rust"; do
			$run "$f" "$passes" >> "$T/times.csv"
		done
	done
	# implementation, op, vertices, pairs, threads, .. becomes the format of the others.
	f=$ZENC/data/relate/100.bin
	for t in $THREADS; do
		BLOOD_THREADS=$t "$T/blood" "$f" "$passes" 100000 >> "$T/times.csv"
		{ "$T/zenc-batch" "$f" 100000 "$passes" "$t"; "$rust" batch "$f" 100000 "$passes" "$t"; } |
			awk -F, -v OFS=, '{ print $1, "threads-" $5, $2, $3, $4, $6, $7, $8 }' >> "$T/times.csv"
	done
done
awk -F, '
	{ k = $4 FS $2 FS $3; if (!(k in seen)) { seen[k] = 1; keys[++n] = k }
	  if (!((k, $1) in low) || $7 + 0 < low[k, $1]) low[k, $1] = $7 + 0
	  if ($1 == "geo") next
	  if ((k in sum) && sum[k] != $8 + 0) { print "different checksum: " $0 > "/dev/stderr"; bad = 1 }
	  sum[k] = $8 + 0 }
	END {
		for (i = 1; i <= n; i++) {
			split(keys[i], f, FS); k = keys[i]
			if (f[1] f[2] ~ /threads/ ? !t++ : f[1] != old)
				print "\n" f[1] " vertices" (f[2] ~ /threads/ ? ", 100,000 pairs" : "") "\n\n| Workload | Blood | Zen C | GEOS | Rust `geo` | Blood / GEOS |\n|---|---:|---:|---:|---:|---:|"
			old = f[1]
			printf "| %s, %s | %.3f | %.3f | %.3f | %.3f | %.2f |\n", f[2], f[3], low[k, "blood"], low[k, "zenc"], low[k, "geos"], low[k, "geo"], low[k, "blood"] / low[k, "geos"]
		}
		exit bad
	}' "$T/times.csv"
