# Point in polygon on real map data

2026-12-29. Which of 27,742 time zone polygons (2,229,251 vertices, up to 34,622 in one) has each of 5,000,000 points? The points were labelled by ArcGIS.
The data isn't in this repository. Two NVIDIA GB10 (arm64 Linux) in the container of `docker/Dockerfile`: `geo` 0.3.0 with Blood 0.0.26,
zenc-geo 0.3.0 with gcc 16.2, GEOS 3.15.1, and GDAL 3.13.4 built with this GEOS. A swap of the Blood and Zen C programs between the two machines
changed the times by less than 1 %.

All four programs work in the same way: an index of the points, then for each polygon the points in its box, a prepared polygon, and one test for each of
these 3,253,750 pairs. The times are in ms, without reading the files. Medians of 3 runs with 1 thread and of 5 runs with more.

| | 1 thread | 10 threads | 20 threads |
|---|---:|---:|---:|
| **Blood, with the faster index (below)** | **801** | **669** | **691** |
| Blood, first run | 1402 | 1277 | 1252 |
| Zen C | 1638 | 1144 | 1166 |
| GEOS, a geometry for each point | 1426 | 912 | 912 |
| GEOS, coordinates (`GEOSPreparedIntersectsXY`) | 1146 | 863 | 904 |
| GDAL (`OGRPreparedGeometryIntersects`, `CPLQuadTree`) | 1450 to 1456 | not run | not run |

1 thread is on a Cortex-X925 core, 10 threads are on all 10 of these, and 20 threads are on all cores. The time of GDAL is that of the first run in each of two
processes: later runs in one process took 1399 to 1814 ms. Its prepared geometry must not be shared by threads.

The parts, with 1 thread:

| | Index of the points | Points in each box | Prepare | Test |
|---|---:|---:|---:|---:|
| **Blood, with the faster index** | 366 | 109 | 59 | 254 |
| Blood, first run | 949 | 127 | 59 | 253 |
| Zen C | 841 | 31 | 117 | 631 |
| GEOS, geometries | 682 | 23 | 56 | 656 |
| GEOS, coordinates | 683 | 21 | 54 | 378 |
| GDAL | 423 to 425 | 126 to 129 | 22 | 834 to 840 |

- The test in Blood is the fastest. With 1 thread it takes 0.39 times as long as GEOS with geometries, and 0.67 times as long as GEOS with coordinates.
- In the first run GEOS was the fastest in total, because `Boxes.of` takes 1.4 times as long as the index of GEOS, and `Boxes.near` also sorts its result.
- Only the test uses the threads, so more of them help little.
- GDAL uses GEOS for the test. GEOS makes its own index at the second question, so for GDAL that is a part of the test and not of "Prepare".

## The faster index

`Boxes.of` had the sort of GEOS, step by step, on each level of its tree. Some results of the predicates depend on that order, but those of `Boxes` don't:
`near` sorts them. So `Boxes` now has a tree of its own (`search_tree` in `geo/tree.blood`): a radix sort of the leaves, by x and then by y in slices, and no
sort for the levels above. The index takes 0.39 times as long as before, and Blood is now faster than GEOS and Zen C in this test, with each number of threads.

| Items in the list | Index before, in µs | After | Search before, in ns | After |
|---:|---:|---:|---:|---:|
| 100,000 points | 9779 | 3683 | 226 | 201 |
| 10,000 points | 683 | 290 | 144 | 132 |
| 1,000 points | 26.4 | 28.1 | same method | |
| 10 points | 0.20 | 0.22 | same method | |

A list with fewer than 2,000 items keeps the old method, because there the radix sort takes longer. The join of 20,000 points and 2,500 zones takes 5.5 ms and
took 5.9 ms. The predicates have the same speed: 0.995 times the time before, the mean of 39 rows with 10, 100 and 1,000 vertices.

Checked after the change, on an Apple M4 Max with seed 281: 31,064 pairs and 90,023 shapes against exact arithmetic, 0 wrong. A new unit test compares `near` with a
test of every envelope, also for NaN, infinite and very large coordinates.

## All steps on threads

The programs above take one polygon at a time, and only the test uses the threads. `geo.par_join` uses them for each step, and Zen C has the same with `rel_join`.
For a fair comparison, GEOS has a program with this method too. The times are in ms, on one GB10, medians of 3 to 7 runs:

| | 1 thread | 10 threads | 20 threads |
|---|---:|---:|---:|
| **Blood, `par_join`** | **803** | **140** | **135** |
| Zen C, `rel_join` | 770 | 190 | 177 |
| GEOS, coordinates | 1162 | 725 | 721 |
| GEOS, a geometry for each point | not run | 768 | 732 |

- GEOS makes its index on one thread, and that takes about 670 ms. Its other steps take about 50 ms with 10 threads.
- The index of Blood takes 38 ms with 10 threads. Tasks sort parts of 65,536 points by x. Then each task takes a slice of them all, and makes a small tree of it.
  A tree over the slices leads to these trees. Each task has its own lists, so this needs no unsafe code.
- One polygon has more than a quarter of the points that are in a polygon. So a polygon with more than 4,096 candidates is divided.

`Boxes` also had a bug, in 0.3.0 and before: a point with NaN in y only, but not in x, could hide its neighbours in the tree, so `near` and `join` missed them.
It is fixed, with a test that failed before.

Checked after this change, on an Apple M4 Max with seed 291: 31,004 pairs and 90,030 shapes against exact arithmetic, 0 wrong. The join of 20,000 points and 2,500
zones on one thread takes the same time as before.

## Answers

The answers: 1,715,217 points are in one polygon, 3,284,783 are in none, and none is in two. All programs gave the same polygon for each point, with each
number of threads. The time zone and the polygon are those of the labels for all points.

These times come from programs with a clock around each part, which aren't in this repository. [`examples/pip`](../examples/pip/main.blood) was the same
method without the clocks, and now uses `par_join`. In the first run it took 1409 ms with 1 thread and 1264 ms with 10 (medians of 3 runs), with the same answers. On a Mac it used 7.0 GB of memory, with the files.
