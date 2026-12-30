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
- [ ] `parity/repair.sh 90000 251230` reports 1 mismatch, in 0.5.0 too. `geo` is right: GEOS loses a part of the shell, and the hole meets a spike. `parity/repair.c` knows
  each of the two cases, but not both in one shape
- [ ] The times of 0.3.0 on Linux and Windows
- [ ] The times of `is_valid` and `repair` against GEOS
