# Known GEOS cases and decisions

The reference is the unprepared C API of GEOS 3.15.1 on x86-64 Linux, built with gcc. A result that differs is a mismatch, unless a decision here
covers it. The decisions are those of `zenc-geo/tests/parity/known.md`.

| # | Case | GEOS 3.15.1 | `geo` |
|---|---|---|---|
| 1 | An empty geometry against a collection with an empty line and a point ([#1594](https://github.com/libgeos/geos/issues/1594)) | `relate` and some patterns crash | `RelateError.EmptyMember`. The judge counts it as "explained" |
| 2 | #1594 (wrong answers), [#1596](https://github.com/libgeos/geos/issues/1596), [#1627](https://github.com/libgeos/geos/issues/1627) | A wrong answer | The same answer |
| 3 | Items that are equal for a `std::sort` | The order depends on the C++ library, and a few results on the order | The order of libstdc++ (`geo/gnu_sort.blood`). Homebrew's GEOS uses libc++, so it isn't a reference |

"geos-self" in the output counts pairs where the answers of GEOS contradict each other, for example `disjoint` and the matrix for a point with a NaN.
`geo` gives the same answers, so they need no decision.

## Repair

`repair` follows the rules of `GEOSMakeValid` with the "structure" method, but not its wrong results. Where the areas differ, `parity/repair.c` counts how often each ring
goes around a point in the difference. These cases aren't mismatches, and the output counts them:

| Count | Case | GEOS 3.15.1 | `geo` |
|---|---|---|---|
| "areas where GEOS is wrong" | A few invalid areas, for example with almost parallel edges | Loses a part of the area, or adds one | The area that the rings go around |
| "holes on a spike" | A hole that meets its shell only where one of them has no width, or less than the rounding | Its rounding decides whether the hole is outside, and then is a polygon | The rounding of `geo` decides |
| "with a line" | A collection where an area has a part without width | Sometimes leaves a line in the area | Only areas |
| "without an answer of GEOS" | GEOS throws | No result | A valid geometry |
| "OutOfRange" | An invalid geometry with extreme coordinates | Often a wrong area | `RepairError.OutOfRange` |

Left out: curves, and texts that GEOS can't read.
