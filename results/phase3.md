# Phase 3: x86-64 Linux

Done on 2026-12-28 with Blood 0.0.25, GEOS 3.15.1, gcc 16.2 and Clang 19.1. `parity/linux.sh` runs it again in a container (`docker/Dockerfile`), in
about 2 minutes with a COUNT of 50000. The long run was `parity/relate.sh 5000000 10` in the same container.

| Input | Size | Mismatches | GEOS crashes, we return an error |
|---|---|---|---|
| Orientation and segment intersection, bit for bit, release and dev builds | 10,000,000 cases | 0 | |
| Damaged WKB | 5,000,000 records | 0 | |
| GEOS and JTS test files, and hand-written cases | 4,719 pairs | 0 | 4 results |
| Random pairs, seed 10 | 5,000,000 pairs | 0 | 2,636 results |
| Random pairs with NaN and infinities, seed 10 | 2,500,000 pairs | 0 | 1,240 results |
| Random pairs with many vertices, seed 10 | 250,000 pairs | 0 | 144 results |

- A pair gives 42 results, so the random pairs are 325,500,000 results.
- The compiled code has no fused multiply-add: 136 products in the release build and 38 in the dev build, 0 fused.
- The only accepted difference is decision 1 in `docs/known.md`.

**The processor was emulated.** The container ran on an Apple M4 Max through Rosetta. The code, compilers, C++ library and GEOS are those of x86-64
Linux, but no Intel or AMD processor was used. Phase 5 repeated the tests on an Intel Xeon, with fewer pairs ([phase5.md](phase5.md)).
