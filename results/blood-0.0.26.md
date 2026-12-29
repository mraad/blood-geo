# geo 0.3.0 with Blood 0.0.26

2026-12-29. The code of `geo` is the same as with Blood 0.0.25: `blood rewrite --to 0.0.26 --from 0.0.25` changes no file. GEOS is 3.15.1.

**Result: the judge finds no wrong answer on three machines, and Windows gives the same bits as the Mac. On the Mac, the answers have the same bits as with 0.0.25, at the same speed.**

| | M4 Max, macOS | Xeon E5-1620 v3, Linux | GB10, arm64 Linux |
|---|---:|---:|---:|
| Seed | 261 | 264 | 265 |
| Unit tests and examples | pass | pass | pass |
| Arithmetic (`parity/signs.py`): cases, wrong | 10,000,000, 0 | 10,000,000, 0 | 10,000,000, 0 |
| Damaged WKB (`parity/run.sh`): records, mismatches | 5,000,000, 0 | 5,000,000, 0 | 5,000,000, 0 |
| Predicates (`parity/exact.sh`): pairs, wrong | 30,806, 0 | 17,727, 0 | 30,874, 0 |
| `is_valid` (`parity/exact.sh`): shapes, wrong | 90,020, 0 | 49,683, 0 | 90,027, 0 |
| `repair` (`parity/repair.sh`): repaired, mismatches | 33,101, 0 | 36,490, 0 | 72,423, 0 |

The random cases are new on each machine. Each run also has the test files of GEOS and JTS. On Linux, `parity/in-container.sh` and `parity/linux.sh` run these checks.

**Windows** (Xeon W-2133, Windows 11, Clang 21.1.8): the unit tests and the examples pass. The predicates, `is_valid` and `repair` write the same bytes as on the Mac, in the release and
the dev build, for 40,000 random pairs, 2,000 with many vertices, 20,000 with NaN or infinity (seed 266), and the 4,728 pairs of the test files. This is the first run of `repair` and
of the test files on Windows. The program has no fused operations. The exact judge itself didn't run there.

**Against Blood 0.0.25**, on the M4 Max:

- The predicates, `is_valid` and `repair` write the same bytes for 100,000 random pairs, 5,000 with many vertices and 100,000 with NaN or infinity (seed 262).
- Time of 56 rows of `bench/`, 0.0.26 divided by 0.0.25: median 0.99, from 0.95 to 1.06. The programs took turns, 8 rounds of 3 passes, smallest time. The first half of the rounds of 0.0.25
  divided by the second half gives 0.95 to 1.10, so no single row shows a real change. All checksums are equal.

Not measured: the times on Linux and Windows. The benchmarks in this repository are still those of 0.0.25.
