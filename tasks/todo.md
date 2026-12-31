# Tasks

- [x] Phase 0: smoke test. Result: go (`results/smoke.md`)
- [x] Phase 1: geometry model and WKB for all 2D types (`results/phase1.md`)
- [x] Phase 2: the OGC predicates and the DE-9IM matrix, 0 mismatches in the GEOS and JTS suites (`results/phase2.md`)
- [x] Phase 3: fuzzing on x86-64 Linux with gcc, 0 mismatches (`results/phase3.md`)
- [x] The tests of `parity/linux.sh` on a real Intel processor and on arm64 Linux (`results/phase5.md`)
- [x] Phase 4: prepared geometries, vectors, threads, and tables against GEOS, Rust `geo` and Zen C (`results/phase4.md`)
- [x] Phase 5: docs, examples, explainer page (`results/phase5.md`)
- [x] Phase 6: less work per call, a join and `contains_point` (`results/phase6.md`)
- [x] `docs/index.html` as a private Artifact: https://claude.ai/artifact/7co4k6iGbKkXq95zqMmhhA
- [x] Public repository
- [x] `geo` 0.1.1: segment pairs with separate boxes are left out sooner. Compared and measured on four machines (`results/geo-0.1.1.md`)
- [x] Range check (`fits`), `is_valid` and `repair`, each a call of its own (`results/repair.md`)
- [x] `geo` 0.3.0: exact answers, with `parity/exact.py` as the judge (`results/exact.md`)
- [x] Blood 0.0.26, with all comparisons on four machines, also `repair` on Windows and `is_valid` and `repair` on x86-64 Linux (`results/blood-0.0.26.md`)
- [x] `examples/pip`, and point in polygon on map data against Zen C, GEOS and GDAL (`results/pip.md`)
- [x] A faster index in `Boxes` and `join`, for lists of 2,000 items or more (`results/pip.md`)
- [x] `geo` 0.4.0: `par_join` and `Boxes.par_of`, and a NaN in y no longer hides neighbours in `Boxes` (`results/pip.md`)
- [x] `geo` 0.5.0: shapes with thousands of parts, a limit for nesting in `Builder`, and `Polygon` moved to `smoke/` (`results/many-parts.md`)
- [x] Blood 0.0.28, with all comparisons on macOS, Linux and Windows (`results/blood-0.0.28.md`)
- [x] `geo` 0.5.1: works as a Git package in another project, with `caps: [.Scheduler]`
- [x] `geo` 0.5.2: parts in a random order, two shapes with many parts, and many edges in one point (`results/many-parts.md`)
- [x] `parity/repair.sh 90000 251230` reported 1 mismatch, but `geo` was right. The hole had a NaN, so GEOS gave no distance and the judge didn't see the spike
- [x] `geo` 0.5.3: WKB limits, validation diagnostics and WKB output (`docs/guide.md`)
- [x] `geo` 0.5.4: planar area, length, perimeter, centroid and distance with GEOS comparisons (`smoke/measure_tests.blood`)
- [x] `geo` 0.5.5: convex hull, indexed distance, proximity queries and measurement benchmarks (`results/measures.md`)
- [x] Distinguish a thin shell from a collapsed one in the repair judge for seed 53101, block nonfinite.12000, case 532 A (`docs/known.md`)
- [ ] The times of 0.3.0 on Linux and Windows
- [ ] The times of `is_valid` and `repair` against GEOS

## geo 0.5.6

Keep finite-input results exact where required. Check against the integer reference and GEOS before accepting a speedup.

- [x] Adaptive polygon area with exact fallback.
- [x] Adaptive polygon centroid with exact fallback and unchanged lower-dimensional rules.
- [x] Convex hull sorting, allocation and exact turn performance.
- [x] Compare real map workloads on macOS and Linux ARM64, including GEOS and BloodGeo.

## geo 0.5.8

- [x] Translate compact rings only when the coordinate differences are exact.
- [x] Bound accumulated errors and decline ambiguous area estimates.
- [x] Check centroid division by its exact residual before accepting either coordinate.
- [x] Accumulate holes and multiple shells independently with per-ring fallback.

## geo 0.5.9

- [x] Bound ordinary centroid products using the magnitudes of the edge terms.
- [x] Accumulate corrections separately for each lane and combine the totals with TwoSum.
- [x] Read two edges at a time and test odd and even edge counts.
- [x] Retry inconclusive centroids with split products, expansions and integers.
