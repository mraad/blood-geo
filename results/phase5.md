# Phase 5: docs, and two Linux machines

2026-12-28. The library is that of phase 4: no file in `geo/` changed.

**0 mismatches on an Intel Xeon and on an NVIDIA GB10.** Before, x86-64 was only emulated, and arm64 Linux was not tested.

| | Intel Xeon E5-1620 v3 (xeon-e5) | NVIDIA GB10, arm64 (gb10) |
|---|---|---|
| Seed | 61 | 51 |
| `blood check`, `lint`, 23 unit tests | clean | clean |
| Orientations and segment pairs, bit for bit, release and dev build | 10,000,000 each, 0 mismatches | 10,000,000 each, 0 mismatches |
| Fused operations in the compiled code | 0 of 136 and 36 products | 0 of 135 and 39 products |
| 5,000,000 damaged WKB records, and the test files | ok | ok |
| GEOS and JTS suites, 4,719 pairs, plain and prepared | 0 mismatches, 4 explained | 0 mismatches, 4 explained |
| Random pairs, plain and prepared | 77,500: 0 mismatches, 32 explained | 155,000: 0 mismatches, 68 explained |
| `examples/run.sh` | ok | ok |
| Time for all but the examples | 2 min 32 s | 2 min 9 s, with the build of the container |

"Explained" is decision 1 in [`docs/known.md`](../docs/known.md): GEOS crashes there.

- **gb10** ran `PLATFORM=linux/arm64 CPUS=16 parity/linux.sh 100000 51` in the container.
- **xeon-e5** has no running Docker, so `parity/in-container.sh 50000 61` ran directly, with gcc 11.4 and a GEOS built with it. Blood, Clang 18 and GEOS
  went into a folder of their own, without root.
- GEOS is now built with `-ffp-contract=off`. On arm64, gcc fuses multiplications and additions by default, and GEOS then isn't the reference.
  On x86-64 without `-march` it changes nothing.

New: [guide](../docs/guide.md), [benchmarks](../docs/benchmarks.md) for three processors, `docs/index.html`, and [`examples/`](../examples).

## Not done

- No AMD processor.
- The Linux runs have fewer random pairs than phase 3 (7,750,000, emulated).
