# Known GEOS cases

Exact arithmetic is the judge (`parity/exact.py`, run by `parity/exact.sh`). For a valid pair with finite coordinates, an answer that isn't exact is an
error in `geo`, also if GEOS gives the same one. Up to version 0.2.0, `geo` copied the wrong answers of GEOS.

## Where GEOS 3.15.1 is wrong

GEOS is wrong in 3,578 of 39,180 random valid pairs ([results/exact.md](../results/exact.md)). The pairs aim at shapes that almost touch, so this rate
doesn't apply to map data. `geo` 0.3.0 has the exact answer for all of them.

| Cause | Example |
|---|---|
| Products of extreme coordinates overflow or underflow | Coordinates near 1e155 or 1e-170: 3,087 of the pairs |
| The rounded crossing point of two edges is at a vertex, or not at the vertex where it must be ([#1627](https://github.com/libgeos/geos/issues/1627)) | Edges that almost touch |
| A closed line, or a line end outside, hides the end of a later line | `MULTILINESTRING ((4 4, 2 4, 2 0, 4 4), (4 0, 3 0, 1 0))` and `POINT (6 4)` |
| An empty member gives its dimension to a collection ([#1594](https://github.com/libgeos/geos/issues/1594)). GEOS can also crash | `POINT EMPTY` and `GEOMETRYCOLLECTION (LINESTRING EMPTY, POINT (1 1))` |
| A line that ends at a point of the other collection ([#1596](https://github.com/libgeos/geos/issues/1596)) | |

## Where there is no exact answer

GEOS can return false for a short pattern when the envelopes are disjoint. Both plain and prepared queries in `geo` check the pattern length first and return `BadPattern` in that case.

For invalid shapes, NaN and infinity, `geo` uses the method of JTS and must not crash. With NaN and infinity a few results depend on how `std::sort` orders equal
items, and `geo/gnu_sort.blood` has the steps of libstdc++.

`parity/relate.sh` counts the differences from GEOS. "geos-self" in its output counts pairs where the answers of GEOS contradict each other, for example
`disjoint` and the matrix for a point with a NaN.

## Repair

`repair` follows the rules of `GEOSMakeValid` with the "structure" method, but not its wrong results. Where the areas differ, `parity/repair.c` counts how often each ring
goes around a point in the difference. These cases aren't mismatches, and the output counts them:

| Count | Case | GEOS 3.15.1 | `geo` |
|---|---|---|---|
| "areas where GEOS is wrong" | A few invalid areas, for example with almost parallel edges | Loses a part of the area, or adds one | The area that the rings go around |
| "holes on a spike" | A hole that meets its shell only where one of them has no width, or less than the rounding | Its rounding decides whether the hole is outside, and then is a polygon | The rounding of `geo` decides |
| "with a line" | A collection where an area has a part without width | Sometimes leaves a line in the area | Only areas |
| "without an answer of GEOS" | GEOS throws | No result | A valid geometry |
| "extreme and valid" | A valid geometry with extreme coordinates | Sometimes calls it invalid | Returns it as it is |
| "OutOfRange" | An invalid geometry with extreme coordinates | Often a wrong area | `RepairError.OutOfRange` |

Left out: curves, and texts that GEOS can't read.

### A thin shell with an outside hole

In seed 53101, block `nonfinite.12000`, case 532 A, GEOS 3.15.1 returns an empty polygon.
The shell is very thin, but its leftmost vertex is unique. Only the two adjacent edges reach that far left.
They leave at different angles, so the shell winds around a small wedge. The separate hole therefore
becomes an area under the structure rule. Both 0.5.2 and 0.5.3 keep it.

The comparison program used the tolerance for measuring an area difference to decide whether the shell
existed. It now also checks the turn at a unique leftmost vertex when GEOS drops the shell.
`parity/repair.sh` pairs this input with a retraced shell and checks that keeping the hole in that case fails.

After `parity/relate.sh` and `parity/repair.sh` have built their programs, replay just this block with

```sh
target/relate/oracle gen 53101 12000 3000 nonfinite > target/replay.cases
target/repair/ours repair < target/replay.cases > target/replay.repair
target/repair/judge target/replay.cases target/replay.repair
```
