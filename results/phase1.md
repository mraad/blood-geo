# Phase 1: all 2D types and WKB

Done on 2026-12-28 with Blood 0.0.25 and GEOS 3.15.1 on an Apple M4 Max. Run it again with `parity/run.sh [COUNT] [SEED]`.

`parity/wkb.c` compares each geometry with GEOS: types, nesting, empty or not, the envelope of each part and ring, and the bits of each coordinate.

| Input | Records | Result |
|---|---|---|
| GEOS and JTS test files, and zenc-geo's hand-written cases | 9,477 | 9,449 the same, 28 not supported (curves), 0 mismatches |
| The small ones of these with random damage, seeds 1 and 2 | 15,000,000 | 0 mismatches, and no crash |

- About 40 % of the damaged records still are a geometry, and then ours has the same content as that of GEOS. For 54 %, both refuse.
- For the other 6 %, only we refuse, which is on purpose: big-endian WKB, types with Z, M or an SRID, curves, and bytes after the end.
  Collections nested deeper than 64 levels are also an error. The unit tests check that, since random damage doesn't make them.
- GEOS refuses 9 texts of the test files, mostly titles that look like WKT. Those aren't in the 9,477.
- The judge itself: one changed bit in the answers is found.

At first the judge dropped 3,895 test geometries that are written as hex WKB, and the converter left out 14 large cases. Both are now included.

Not measured: the speed of this reader. That is part of phase 4. Nothing ran on Linux.
