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

Thousands of edges that meet in one point still take long. Version 0.5.2 needs much less time and memory for them, see below.

## Nesting

`repair` calls itself for each level of a collection. `from_wkb` refused more than 64 levels, but `Builder` didn't, and 20,000 levels stopped the program. Now
`Builder.begin` gives `Error.TooDeep`.

## Other shapes

The number of instructions of four other workloads is 0.997 to 1.007 times that of 0.4.0: two polygons and a point in a polygon, prepared polygons with small ones, and the join.

## Version 0.5.2: random order, two large shapes, and one point

2026-12-30, on the same Mac, which was busy. The times are from one run, and the memory is the peak of the whole program. "Random" means squares on a grid, with the parts in a random order.

| | 0.5.1 | 0.5.2 | GEOS 3.15.1 |
|---|---:|---:|---:|
| `is_valid`, 20,000 squares, random | 4,422 ms | 40 ms | 30 ms |
| `is_valid`, 40,000 squares, random | not run | 85 ms | 57 ms |
| `intersects`, two times 50,000 squares, in order | 10,879 ms | 101 ms | 17,511 ms |
| The same, the first one prepared | 5,396 ms | 160 ms | not run |
| `relate`, two times 2,000 triangles around one point | 8,484 ms, 7.2 GB | 1,711 ms, under 0.1 GB | 3,305 ms, 1.2 GB |
| `is_valid`, 4,000 holes that touch in one point | 3,479 ms, 1.0 GB | 1,318 ms, under 0.1 GB | not run |
| `is_valid`, 400 such holes, coordinates of 1e60 | 1,720 ms | 15 ms | not run |

- The tree over the edges wasn't sorted, because an edge is near the next one. That isn't so for parts in a random order. Now the tree is sorted from 64 rings and lines on.
- The index by height was only made for polygons that overlap in a collection. Now it is also made if both shapes have 64 elements or more.
- For edges that meet in one point, each pair was kept. Now each edge is kept once.
- For coordinates below 1e-50 or above 1e50, `is_valid` had the steps of GEOS, to give the same errors. The answers are exact since 0.3.0, so these steps are gone.

Edges in one point still take four times as long if there are twice as many. Many lines that *cross* in one point, inside their segments, still need memory for each pair.

The checks, with seed 251231: 0 wrong in 30,937 pairs and 90,009 shapes (`parity/exact.sh`), and 0 mismatches in `parity/run.sh` and `parity/repair.sh`. For 81,500 random pairs, half of them with NaN and infinities (seed 777),
`relate`, `is_valid` and `repair` give the same bytes as 0.5.1. With 10 vertices, four workloads take 1.002 to 1.007 times as many instructions.

On Linux, `parity/in-container.sh 100000 251232` passes on an Intel Xeon E5-1620 v3, on an NVIDIA GB10, and in Docker (arm64) on the M4 Max: 0 wrong in 17,751 pairs and 49,688 shapes, and 0 mismatches of `repair`.
All three have the same counts. Windows wasn't tested.
