# Point in polygon on real map data

2026-12-29. Which of 27,742 time zone polygons (2,229,251 vertices, up to 34,622 in one) has each of 5,000,000 points? The points were labelled by ArcGIS.
The data isn't in this repository. Two NVIDIA GB10 (arm64 Linux) in the container of `docker/Dockerfile`: `geo` 0.3.0 with Blood 0.0.26,
zenc-geo 0.3.0 with gcc 16.2, GEOS 3.15.1, and GDAL 3.13.4 built with this GEOS. A swap of the Blood and Zen C programs between the two machines
changed the times by less than 1 %.

All four programs work in the same way: an index of the points, then for each polygon the points in its box, a prepared polygon, and one test for each of
these 3,253,750 pairs. The times are in ms, without reading the files. Medians of 3 runs with 1 thread and of 5 runs with more.

| | 1 thread | 10 threads | 20 threads |
|---|---:|---:|---:|
| Blood | 1402 | 1277 | 1252 |
| Zen C | 1638 | 1144 | 1166 |
| GEOS, a geometry for each point | 1426 | 912 | 912 |
| GEOS, coordinates (`GEOSPreparedIntersectsXY`) | 1146 | 863 | 904 |
| GDAL (`OGRPreparedGeometryIntersects`, `CPLQuadTree`) | 1450 to 1456 | not run | not run |

1 thread is on a Cortex-X925 core, 10 threads are on all 10 of these, and 20 threads are on all cores. The time of GDAL is that of the first run in each of two
processes: later runs in one process took 1399 to 1814 ms. Its prepared geometry must not be shared by threads.

The parts, with 1 thread:

| | Index of the points | Points in each box | Prepare | Test |
|---|---:|---:|---:|---:|
| Blood | 949 | 127 | 59 | 253 |
| Zen C | 841 | 31 | 117 | 631 |
| GEOS, geometries | 682 | 23 | 56 | 656 |
| GEOS, coordinates | 683 | 21 | 54 | 378 |
| GDAL | 423 to 425 | 126 to 129 | 22 | 834 to 840 |

- The test in Blood is the fastest. With 1 thread it takes 0.39 times as long as GEOS with geometries, and 0.67 times as long as GEOS with coordinates.
- **In total GEOS is the fastest here**, because `Boxes.of` takes 1.4 times as long as the index of GEOS, and `Boxes.near` also sorts its result.
- Only the test uses the threads, so more of them help little.
- GDAL uses GEOS for the test. GEOS makes its own index at the second question, so for GDAL that is a part of the test and not of "Prepare".

The answers: 1,715,217 points are in one polygon, 3,284,783 are in none, and none is in two. All programs gave the same polygon for each point, with each
number of threads. The time zone and the polygon are those of the labels for all points.

These times come from programs with a clock around each part, which aren't in this repository. [`examples/pip`](../examples/pip/main.blood) is the same method
without the clocks: 1409 ms with 1 thread and 1264 ms with 10 (medians of 3 runs), and the same answers. On a Mac it used 7.0 GB of memory, with the files.
