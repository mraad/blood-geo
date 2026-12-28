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

Left out: curves, and texts that GEOS can't read.
