# The exact judge, first run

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
