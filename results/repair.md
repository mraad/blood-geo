# geo 0.2.0: `fits`, `is_valid` and `repair` compared with GEOS

2026-12-29, Blood 0.0.25 and GEOS 3.15.1, built with gcc. `parity/repair.sh` makes these counts. A third of the random pairs is plain, a third has NaN and infinities,
and a third has many vertices. Each run also has the shapes of the GEOS and JTS test files.

| | Mac, seed 303 | Mac, seed 305 | gb10, arm64 Linux, seed 306 |
|---|---:|---:|---:|
| Random pairs | 1,350,000 | 900,000 | 1,500,000 |
| `is_valid`: the answer of `GEOSisValid` | 2,709,438 | 1,809,438 | 2,997,438 |
| `is_valid`: mismatches | 0 | 0 | 0 |
| Valid, and back as they were | 1,980,516 | 1,325,400 | 2,192,005 |
| Repaired | 491,327 | 326,097 | 543,146 |
| Repairs: mismatches | 0 | 0 | 0 |
| Refused: `OutOfRange` | 207,884 | 138,351 | 229,795 |
| Refused: `Unsettled` | 0 | 0 | 2 |
| Areas where GEOS is wrong | not counted alone | 43 | 103 |
| Holes on a spike | not counted alone | 6 | 11 |

[known.md](../docs/known.md#repair) explains the last two rows. For seed 303 the judge still counted parts of areas there, not areas.

`parity/linux.sh 200000 305` on gb10 is also right: unit tests, arithmetic, WKB, the predicates, and this comparison. x86-64 Linux wasn't available, so it isn't tested.

## Zen C

`zenc-geo` has the same repair, in `relate/repair.zc`. For 180,000 random shapes (seed 304) its repairs have the same bits as those of Blood, and `is_valid` gives the same answers.

## Time

One run on the M4 Max with other work on it, for the whole program with reading and writing:

| Shape | Blood | Zen C |
|---|---:|---:|
| A ring with 100,000 vertices and one crossing | 0.11 s | 0.13 s |
| A bow tie with holes, 100,000 vertices | 0.49 s | 0.46 s |

## What the comparison found

- With extreme coordinates `is_valid` was wrong in 1 of 1,809,438 answers: GEOS had an error. After it finds a wrong contact, GEOS still takes the first pair of
  each later chain, and an error there replaces the answer. `is_valid` now has the same steps for such coordinates.
- A hole that touches its shell only at the end of a spike is outside the shell. An earlier version took one point of the hole to decide that, which was wrong.
