# geo 0.1.1: the comparison with GEOS on four machines

2026-12-28, Blood 0.0.25 and GEOS 3.15.1. Version 0.1.1 leaves out pairs of segments with separate boxes sooner. The answers are still those of GEOS:
**0 mismatches**. Times: [benchmarks](../docs/benchmarks.md).

| | Mac | xeon-e5, Intel | gb10, arm64 | xeon-w, Windows |
|---|---|---|---|---|
| Seed | 131 | 132 | 121 | 133 |
| `check`, `lint`, 28 unit tests | ok | ok | ok | ok |
| Examples | ok | ok | not run | ok |
| Random pairs, plain and prepared | 310,000: 0 mismatches, 136 explained | 155,000: 0 mismatches, 88 explained | 310,000: 0 mismatches, 180 explained | 123,000: the bytes of the Mac |
| GEOS and JTS suites, 4,719 pairs | 0 mismatches, 4 explained | 0 mismatches, 4 explained | 0 mismatches, 4 explained | not run |
| 5,000,000 damaged WKB records | 0 mismatches | 0 mismatches | 0 mismatches | not run |
| 10,000,000 orientations and segment pairs, release and dev | 0 mismatches | 0 mismatches | not run | not run |
| Fused operations, release | 0 of 157 products | 0 of 134 products | not run | 0 of 147 products |

"Explained" is decision 1 in [`docs/known.md`](../docs/known.md): GEOS crashes there. On Windows a release and a dev build gave the bytes that the Mac gives for
the same file, and the Mac was compared with GEOS for that seed: 0 mismatches, 72 explained.

`robust.blood` did not change in 0.1.1. The products of xeon-w are counted in `parity.main`, those of the other two in `smoke.main`.
