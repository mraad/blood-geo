# Phase 6: less work per call, a join, and Windows

2026-12-28, Blood 0.0.25. The rows with one thread take 30 to 36 % less time than in phase 5, and the answers are still those of GEOS. Times and the gain
of each change: [benchmarks](../docs/benchmarks.md).

New in the library: `geo.join`, `geo.Boxes`, and `contains_point` for a prepared shape. [The guide](../docs/guide.md) explains them.

## Checks

| | Mac | xeon-e5, Intel | gb10, arm64 | xeon-w, Windows |
|---|---|---|---|---|
| Seed | 102 | 91 | 82 | 111 |
| `check`, `lint`, 28 unit tests, examples | ok | ok | ok | ok |
| Random pairs, plain and prepared | 310,000: 0 mismatches, 164 explained | 155,000: 0 mismatches, 100 explained | 310,000: 0 mismatches, 228 explained | 123,000: the bytes of the Mac |
| GEOS and JTS suites, 4,719 pairs | 0 mismatches, 4 explained | 0 mismatches, 4 explained | 0 mismatches, 4 explained | not run |
| 10,000,000 orientations and segment pairs, release and dev | 0 mismatches | 0 mismatches | 0 mismatches | not run |
| Fused operations, release | 0 | 0 | 0 | 0 of 147 products |

"Explained" is decision 1 in [`docs/known.md`](../docs/known.md): GEOS crashes there. On Windows a release and a dev build gave the bytes that the Mac gives for
the same file, and the Mac was compared with GEOS for that seed.

Six faults planted in the new code were all found by the unit tests.

## What went wrong on the way

- Without the sort, the tree gave other answers than GEOS for NaN and infinite coordinates: 562 in one run. The sort stays for those. Leaving out nodes
  gave 4 more, so that is for finite coordinates only. Unit tests cover both.
- The first Mac times were taken while other programs were busy, with a spread of up to 63 %. They were measured again and replaced.

## Not done

- xeon-w has the times and the answers above, but not the suites or the damaged WKB records.
- Loading a file takes longer than before.
