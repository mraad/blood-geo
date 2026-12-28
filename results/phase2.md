# Phase 2: the predicates and the DE-9IM matrix

Done on 2026-12-28 with Blood 0.0.25 and GEOS 3.15.1 on an Apple M4 Max. Run it again with `parity/relate.sh [COUNT] [SEED]`, in about a minute.

Each pair gives 42 results: 10 predicates, the matrix and 10 patterns, for (A, B) and (B, A).

| Input | Pairs | Same | Mismatches | GEOS crashes, we return an error |
|---|---|---|---|---|
| GEOS and JTS test files, and hand-written cases | 4,719 | 198,194 | 0 | 4 |
| Random, seeds 1 and 3 | 400,000 | 16,799,772 | 0 | 228 |
| Random with NaN and infinities, seeds 1 and 3 | 200,000 | 8,399,916 | 0 | 84 |
| Random with many vertices, seeds 1 and 3 | 20,000 | 839,996 | 0 | 4 |

- The crashes are GEOS issue [#1594](https://github.com/libgeos/geos/issues/1594), decision 1 in `zenc-geo/tests/parity/known.md`.
- 24 cases of the files are left out: GEOS can't read them, or they have a curve.
- One changed answer is found.

## Which GEOS

Where two items are equal, some results of GEOS depend on the sort of the C++ library. The reference is Linux, so `geo/gnu_sort.blood` has the
steps of libstdc++. Homebrew's GEOS uses Apple's library: against it, 20,000 random pairs (seed 5) gave 14 mismatches, all with coordinates near
1e155 or 1e-170. Against the same GEOS version built with g++, 200,000 pairs of that seed gave 0. `parity/relate.sh` uses that build. On the test
files both builds give the same bytes.

## Found on the way

The first run with NaN had 8 mismatches in one pair. The port tested the direction of a ring after it removed the repeated points, and Zen C before.
That is the same for finite rings, but not for a ring of 4 points with a NaN. It now follows the original, and a unit test covers it.

## Not in this phase

- Prepared geometries, the height index for rays, the hash table of vertices and the vector loops of `zenc-geo`. They only add speed: phase 4.
- Speed. One run over most of the test files took 19.6 s, and GEOS 17.9 s. A few large cases take most of that, so it isn't a benchmark.
- Linux. Nothing ran there yet: phase 3.
