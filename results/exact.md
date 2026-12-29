# The exact judge

`parity/exact.py` finds the DE-9IM from its definition with exact fractions. 2026-12-29, Apple M4 Max.

## Is the judge right?

| Check | Result |
|---|---|
| Hand-made cases, with GEOS issues 1594, 1596 and 1627, each also swapped | 33, 0 failed |
| Answers stated in the GEOS and JTS test files | 6,659 checked, 1 differs |
| The same pairs with rings turned and members in another order | 13,107 checked, 0 changed |
| Common interior point of two lines, by separate code with exact decimals | 1,964 checked, 0 differ |
| Validity against GEOS, 6,000 shapes | 45 differ, all with coordinates near 1e155 or 1e-170 |

The stated answer that differs is `robust-TestRobustRelateFloat:1`: it takes 0.95 and 0.05 as decimals, and the doubles are inside the triangle.

## Who is wrong?

60,000 random pairs (`oracle gen`, seeds 201 to 204, 15,000 each). 39,180 are valid and judged. GEOS 3.15.1 built with gcc (libstdc++), GEOS 3.15.1 from
Homebrew (Clang, libc++) and `geo` 0.2.0 are each wrong in 3,578 pairs, and the two GEOS builds have the same counts for each operation.
The generator aims at shapes that almost touch, so these rates don't apply to map data.

| Coordinates | Judged | Wrong |
|---|---|---|
| Integers | 8,786 | 47 |
| Fractions of a normal size | 20,064 | 444 |
| Near 1e155 or 1e-170 | 10,330 | 3,087 |

Causes of the 491 wrong pairs at normal sizes, sorted by a script from the shape of the input and the difference:

| Cause | Pairs |
|---|---|
| Two edges meet close to a vertex or to another crossing (probably rounding), and a few collections | 351 |
| The matrix misses that an end of a line is outside a point or a line | 76 |
| An empty member of a collection (#1594) | 64 |

Example with integers: `POLYGON ((2 2, 4 2, 4 4, 2 4, 2 2))` is covered by
`GEOMETRYCOLLECTION (POLYGON ((4 1, -2 3, -4 9, 0 9, 4 9, 4 1)), MULTIPOINT ((5 0)))`. GEOS gives `2F2111212`, and the exact matrix is `2FF11F212`.

## Do `is_valid`, `repair` and `fits` help?

The same 60,000 pairs, with `geo` 0.2.0 and zenc-geo 0.2.0. Both libraries have the same counts, and their 120,000 repairs are the same shapes.
"Normal" is without coordinates near 1e155 or 1e-170. The truth for a repaired pair is the exact answer for the repaired shapes.

| Normal pairs | Pairs | Wrong |
|---|---|---|
| Both shapes valid | 28,850 | 491 |
| The same after `repair`, which returns valid shapes unchanged | 28,850 | 491 |
| One or both invalid, not repaired | 14,065 | 5,091 |
| The same after `repair` | 14,065 | 266 |

- `is_valid` agrees with the exact judge for all 42,915 normal pairs, and all 14,065 repairs are exactly valid.
- `fits` with limits of 1e9 stops 1,253 of the 3,087 wrong pairs with extreme coordinates. The other 1,834 have coordinates near 1e-170, which lie inside any limits.

## geo 0.3.0: exact answers

`geo` now decides by exact signs and keeps the two edges of a crossing. 2026-12-29, Apple M4 Max, `parity/exact.sh` and `parity/repair.sh`. Each pair is judged for 42
answers, plain and prepared.

| Pairs | Judged | Wrong, 0.2.0 | Wrong, 0.3.0 |
|---|---|---|---|
| Seeds 201 to 204, as above | 39,180 | 3,578 | 0 |
| `parity/exact.sh 40000 78`: random, with many vertices, and the GEOS and JTS test files | 31,059 | not run | 0 |
| Of these runs: pairs of the GEOS and JTS test files | 4,453 | not run | 0 |
| `is_valid`, in shapes, same command | 90,029 | not run | 0 |

- 251,000 pairs (200,000 random, 1,000 with many vertices, 50,000 with NaN or infinity) have the same bits in all answers as zenc-geo with the same change.
- `parity/signs.py`, run by `TIMES=0 ./smoke.sh`: 10,000,000 cases of orientation, ring direction and two segments. 2,495,761 judged, 0 wrong. 2,342,250 differ from GEOS, which
  rounds, and most of these have extreme coordinates.
- Against GEOS 3.15.1 built with gcc, `parity/relate.sh 20000 5` counts 14,020 different results of 840,000, and 660 of 198,198 in the test files. The judge above decides about these.
- `parity/repair.sh 60000 9`: 19,786 repaired, 0 mismatches. 612 shapes with extreme coordinates are valid, and GEOS calls them invalid.
- Time of 52 rows of `bench/`, 0.3.0 divided by 0.2.0: median 0.99, slowest row 1.09 (polygon-polygon relate, 10,000 vertices). All checksums are equal.
- Collections of squares that overlap, with one polygon around them. The exact answer needs the location of each corner and each crossing of the squares. 84 calls,
  processor time, equal answers:

  | Squares | Vertices of the polygon | 0.2.0 | 0.3.0 |
  |---|---|---|---|
  | 3,600, all inside | 14,400 | 1.38 s | 2.65 s |
  | 900, all inside | 3,600 | 0.16 s | 0.38 s |
  | 900, some cross the polygon | 3,600 | 0.14 s | 0.36 s |
  | 9, all inside, 2,000 pairs | 40 | 0.55 s | 0.88 s |

- The slowest pair of the test files (`TestOverlay-shapely-829:1`, 84 calls): 19 s before, 18 s now. The judge agrees with its answers.
- Intel Xeon E5-1620 v3 with Linux and Intel Xeon W-2133 with Windows: the unit tests and the examples pass. All answers of the predicates and `is_valid` have the same bits as on the
  Mac, for 40,000 random pairs, 10,300 with many vertices, 20,000 with NaN or infinity, and the 4,677 pairs of the test files. The same is true for zenc-geo.
- NVIDIA GB10 (arm64) with Linux and gcc 16.2, `PLATFORM=linux/arm64 parity/linux.sh 200000 23`: all checks pass. The judge finds 0 wrong in 31,033 pairs, 90,012 shapes and
  10,000,000 cases of the arithmetic, and `repair` has 71,923 repairs and 0 mismatches.
- Intel Xeon E5-1620 v3 with Linux and gcc 11.4, the checks of `parity/in-container.sh` with the final code and seed 24: all pass. The judge finds 0 wrong in 17,753 pairs, 49,692
  shapes and 10,000,000 cases of the arithmetic, and `repair` has 36,231 repairs and 0 mismatches.
- Not run on Windows: the exact judge itself and `repair`. The location of many points by height (`Side.rays`) came after its run. On the Mac it changes none of the answers compared
  there. The times are only from the Mac.
