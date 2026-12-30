# geo 0.5.0 with Blood 0.0.28

2026-12-30. The code of `geo` is the same as with Blood 0.0.26: `blood rewrite --to 0.0.28 --from 0.0.26` changes no file. GEOS is 3.15.1. Version 0.0.27 was left out.

**Result: the judge finds no wrong answer on macOS and Linux, and Windows gives the same bits as the Mac. On the Mac, the answers have the same bits as with 0.0.26, at the same speed.**

| | M4 Max, macOS | x86-64 Linux, emulated on the M4 Max | arm64 Linux, in Docker on the M4 Max |
|---|---:|---:|---:|
| Seed | 601 | 701 | 702 |
| Unit tests | pass | pass | pass |
| Arithmetic (`parity/signs.py`): cases, wrong | 10,000,000, 0 | 10,000,000, 0 | 10,000,000, 0 |
| Damaged WKB (`parity/run.sh`): records, mismatches | 5,000,000, 0 | 5,000,000, 0 | 5,000,000, 0 |
| Predicates (`parity/exact.sh`): pairs, wrong | 30,954, 0 | 17,748, 0 | 17,830, 0 |
| `is_valid` (`parity/exact.sh`): shapes, wrong | 90,030, 0 | 49,702, 0 | 49,684, 0 |
| `repair` (`parity/repair.sh`): repaired, mismatches | 33,127, 0 | 36,056, 0 | 36,065, 0 |

The examples pass on the Mac. The programs have no fused operations.

**Windows** (Xeon W-2133, Windows 11, Clang 21.1.8): the 42 unit tests of `geo` and the examples pass. The predicates, `is_valid` and `repair` write the same bytes as on the Mac, in the
release and the dev build, for 40,000 random pairs, 2,000 with many vertices, 20,000 with NaN or infinity (seed 703), and the 4,728 pairs of the test files. The program has no fused
operations. The exact judge didn't run there. The 5 tests of `smoke/` can't run there, also not with 0.0.26: `smoke/` links GEOS, and has no settings for that on Windows.

**Against Blood 0.0.26**, on the M4 Max:

- The predicates, `is_valid` and `repair` write the same bytes for 50,000 random pairs, 2,400 with many vertices, 50,000 with NaN or infinity (seed 602), and the 4,728 pairs of the
  test files of GEOS and JTS. The dev build of 0.0.28 writes these bytes too.
- Time of 58 rows of `bench/`, 0.0.28 divided by 0.0.26: median 0.99, from 0.82 to 1.04. The programs took turns, 4 rounds, smallest time. The Mac had other work, so no single row
  shows a real change. All checksums are equal.
