# Tasks

- [x] Phase 0: smoke test. Result: go (`results/smoke.md`)
- [ ] Decision: start phase 1?
- [ ] Phase 1: geometry model and WKB for all 2D types. Done when the GEOS suite files load and bad input gives errors
- [ ] Phase 2: port `zenc-geo/relate/`: matrix, locate, edges, node, engine. Done at 0 mismatches in the GEOS and JTS suites
- [ ] Phase 3: fuzzing against GEOS on Linux x86-64 with gcc. Done at 0 unexplained mismatches
- [ ] Phase 4: spatial index, SIMD filters, batches on threads. Tables against GEOS, Rust `geo` and Zen C
- [ ] Phase 5: docs, examples, explainer page
