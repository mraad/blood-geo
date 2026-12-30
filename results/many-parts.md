# Shapes with many parts

2026-12-30, `geo` 0.5.0 against 0.4.0, on an Apple M4 Max. The Mac was busy with other work, so small differences mean nothing here.

## A point in a prepared shape

`contains_point` went through all parts of a multipolygon, and all holes of a polygon. Now it goes once through the edges at the height of the point, and takes only
the rings that have one. The shapes are squares on a grid. The times are in ns for one point:

| Parts | Multipolygon, 0.4.0 | 0.5.0 | GEOS 3.15.1 | Holes, 0.4.0 | 0.5.0 |
|---:|---:|---:|---:|---:|---:|
| 1 | 23 | 15 | not run | 25 | 27 |
| 100 | 256 | 35 | 82 | 93 | 46 |
| 1,000 | 2,573 | 73 | 177 | 562 | 90 |
| 10,000 | 26,320 | 148 | 457 | 7,109 | 195 |
| 100,000 | 453,718 | 549 | 1,538 | 104,082 | 747 |

The times of 0.5.0 are the smallest of 3 runs, and the others are from one run. GEOS is `GEOSPreparedContainsXY`. A collection still takes its polygons one after the other.

`bench join REPS` has a row for this: one zone with 10,000 parts. For 20,000 points it takes 3.5 ms, and took 769 ms.

## Repair

For each part that doesn't touch the others, `repair` looked at all rings to find those around it. Now a tree over the envelopes gives them. The shapes are squares
on a grid, and one of them is a bow tie. The times are in ms, the smallest of 2 runs for 0.4.0 and of 3 for 0.5.0:

| Parts | 0.4.0 | 0.5.0 |
|---:|---:|---:|
| 1,000 | 5.0 | 4.5 |
| 10,000 | 144 | 155 |
| 20,000 | 622 | 242 |
| 40,000 | 1,381 | 789 |
| 80,000 | 7,697 | 1,075 |

Thousands of edges that meet in one point still take long.

## Nesting

`repair` calls itself for each level of a collection. `from_wkb` refused more than 64 levels, but `Builder` didn't, and 20,000 levels stopped the program. Now
`Builder.begin` gives `Error.TooDeep`.

## Other shapes

The number of instructions of four other workloads is 0.997 to 1.007 times that of 0.4.0: two polygons and a point in a polygon, prepared polygons with small ones, and the join.
