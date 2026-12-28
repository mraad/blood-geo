# Phase 4: speed

2026-12-28, on an Apple M4 Max with 12 performance cores (macOS 27.3.1), Blood 0.0.25, GEOS 3.15.1 (Homebrew) and Rust `geo` 0.33.

**Blood is faster than GEOS in 59 of 60 rows, and takes 0.26 to 1.03 times its time.** The one slower row is `contains` with a prepared
polygon of 10 vertices. Against Zen C, which has the same algorithm, Blood takes 0.96 to 1.89 times as long. The gap is largest for
polygons with 10 vertices. The answers are the same: 0 mismatches.

## What changed

| Change | Effect |
|---|---|
| Rays over rings with more than 16 edges use vectors of 4 numbers | Point in polygon with 10,000 vertices: 76 to 43 ms |
| A hash table of vertices, to skip a tree search at most nodes | `line-polygon relate` with 10,000 vertices: 1,099 to 286 ms |
| The tree sorts small items with their key, not indexes, and the nodes are sorted as points | Up to 16 % at 1,000 and 10,000 vertices |
| `Geom.prepare` keeps the edges, the tree, the table and the edges by height | 1,000 small polygons against each of 4 polygons with 10,000 vertices, `intersects`: 184 to 10 ms |

Threads needed no code in `geo`. `std.tasks.par_map_dynamic` calls the predicates, and 12 threads are 11 times as fast as one.

## A bug that the comparison first hid

The first version of the prepared path gave other answers than the plain one for some polygons with a hole outside the shell.
`parity/relate.sh` said "0 mismatch", because it marked such a difference with a number that the judge counts as "unsupported". That
count was 218 and not 0, which showed the problem. The marker is now a number that counts as a mismatch, the bug is fixed, and
a unit test covers it.

## Method

`./bench.sh 2 3`: the four programs take turns, with 2 rounds of 3 passes after 2 passes to warm up. The number is the smallest time in
ms. The data and workloads are those of zenc-geo: 24 to 24,000 pairs, or 4 polygons against 1,000 points or small polygons each. "Prepared"
includes the time to prepare, and for Blood a copy of the polygon. Blood, Zen C and GEOS must give the same checksum in each row, or the
script fails. Other programs were open on the Mac.

Rust `geo` is slower than Blood in 53 rows. It is 1.6 to 5.4 times as fast in the other 7: plain `polygon-points` at all sizes, and the
three plain `intersects` rows with 10 vertices.

## Comparison with GEOS

Each question is asked plain and prepared. Mac, seed 31: the suites (4,719 pairs) and 155,000 random pairs, 0 mismatches. x86-64 Linux
(emulated), seed 41: the suites, 77,500 random pairs and 10,000,000 orientations and segment pairs, 0 mismatches.

## Not done

- No reuse of memory between calls, as Zen C has. That is the likely cause of the gap for small polygons, but it was not measured.
- No times on Linux. The Linux container runs on an emulated processor, so times there mean nothing. Phase 5 has times on two Linux machines ([benchmarks.md](../docs/benchmarks.md)).
- The data are synthetic star polygons and lines.

## Times in ms

### 10 vertices

| Workload | Blood | Zen C | GEOS | Rust `geo` | Blood / GEOS |
|---|---:|---:|---:|---:|---:|
| polygon-polygon, intersects | 6.198 | 3.365 | 17.229 | 3.708 | 0.36 |
| polygon-polygon, contains | 6.178 | 3.530 | 10.886 | 76.183 | 0.57 |
| polygon-polygon, touches | 6.209 | 3.404 | 16.761 | 76.379 | 0.37 |
| polygon-polygon, relate | 20.169 | 11.161 | 40.490 | 76.235 | 0.50 |
| line-polygon, intersects | 2.781 | 1.890 | 6.981 | 1.400 | 0.40 |
| line-polygon, crosses | 14.098 | 9.782 | 26.489 | 50.512 | 0.53 |
| line-polygon, relate | 21.274 | 13.826 | 34.250 | 51.008 | 0.62 |
| polygon-points, contains | 0.252 | 0.184 | 0.560 | 0.046 | 0.45 |
| polygon-points prepared, contains | 0.097 | 0.089 | 0.129 | 1.456 | 0.76 |
| polygon-small, intersects | 0.663 | 0.376 | 1.715 | 0.333 | 0.39 |
| polygon-small prepared, intersects | 0.540 | 0.353 | 0.640 | 5.697 | 0.84 |
| polygon-small prepared, contains | 0.776 | 0.496 | 0.750 | 5.496 | 1.03 |
| polygon-small prepared, relate | 1.603 | 0.846 | 2.539 | 5.453 | 0.63 |

### 100 vertices

| Workload | Blood | Zen C | GEOS | Rust `geo` | Blood / GEOS |
|---|---:|---:|---:|---:|---:|
| polygon-polygon, intersects | 2.937 | 2.499 | 7.200 | 25.565 | 0.41 |
| polygon-polygon, contains | 1.572 | 1.305 | 4.779 | 89.495 | 0.33 |
| polygon-polygon, touches | 2.929 | 2.483 | 7.961 | 89.150 | 0.37 |
| polygon-polygon, relate | 10.390 | 8.113 | 20.589 | 89.377 | 0.50 |
| line-polygon, intersects | 1.660 | 1.230 | 3.204 | 9.507 | 0.52 |
| line-polygon, crosses | 6.243 | 5.431 | 21.191 | 74.800 | 0.29 |
| line-polygon, relate | 11.445 | 9.924 | 24.399 | 74.920 | 0.47 |
| polygon-points, contains | 0.628 | 0.527 | 1.360 | 0.295 | 0.46 |
| polygon-points prepared, contains | 0.169 | 0.173 | 0.269 | 2.255 | 0.63 |
| polygon-small, intersects | 2.122 | 1.695 | 5.780 | 4.319 | 0.37 |
| polygon-small prepared, intersects | 0.866 | 0.581 | 1.293 | 8.838 | 0.67 |
| polygon-small prepared, contains | 1.243 | 0.855 | 1.408 | 8.914 | 0.88 |
| polygon-small prepared, relate | 2.627 | 1.563 | 4.227 | 8.818 | 0.62 |

### 1000 vertices

| Workload | Blood | Zen C | GEOS | Rust `geo` | Blood / GEOS |
|---|---:|---:|---:|---:|---:|
| polygon-polygon, intersects | 2.994 | 2.704 | 5.463 | 209.814 | 0.55 |
| polygon-polygon, contains | 1.537 | 1.361 | 3.699 | 230.183 | 0.42 |
| polygon-polygon, touches | 2.945 | 2.649 | 6.326 | 230.645 | 0.47 |
| polygon-polygon, relate | 46.387 | 38.933 | 80.878 | 230.612 | 0.57 |
| line-polygon, intersects | 1.894 | 1.621 | 2.631 | 56.465 | 0.72 |
| line-polygon, crosses | 15.178 | 13.298 | 35.158 | 168.373 | 0.43 |
| line-polygon, relate | 36.116 | 31.740 | 62.537 | 168.564 | 0.58 |
| polygon-points, contains | 4.471 | 4.284 | 8.371 | 2.470 | 0.53 |
| polygon-points prepared, contains | 0.845 | 0.839 | 1.845 | 7.074 | 0.46 |
| polygon-small, intersects | 16.868 | 15.540 | 37.755 | 39.797 | 0.45 |
| polygon-small prepared, intersects | 2.054 | 1.587 | 5.014 | 24.163 | 0.41 |
| polygon-small prepared, contains | 5.700 | 4.072 | 8.117 | 24.244 | 0.70 |
| polygon-small prepared, relate | 13.315 | 9.267 | 20.302 | 23.996 | 0.66 |

### 10000 vertices

| Workload | Blood | Zen C | GEOS | Rust `geo` | Blood / GEOS |
|---|---:|---:|---:|---:|---:|
| polygon-polygon, intersects | 4.623 | 4.361 | 6.909 | 1060.570 | 0.67 |
| polygon-polygon, contains | 1.682 | 1.596 | 3.422 | 913.373 | 0.49 |
| polygon-polygon, touches | 4.553 | 4.306 | 7.966 | 912.558 | 0.57 |
| polygon-polygon, relate | 445.411 | 367.363 | 831.935 | 912.703 | 0.54 |
| line-polygon, intersects | 1.410 | 1.302 | 1.865 | 645.256 | 0.76 |
| line-polygon, crosses | 55.792 | 48.335 | 101.609 | 491.644 | 0.55 |
| line-polygon, relate | 264.765 | 229.598 | 437.663 | 491.161 | 0.60 |
| polygon-points, contains | 43.097 | 42.600 | 80.585 | 26.247 | 0.53 |
| polygon-points prepared, contains | 8.524 | 8.868 | 24.380 | 107.579 | 0.35 |
| polygon-small, intersects | 183.916 | 172.682 | 339.782 | 377.423 | 0.54 |
| polygon-small prepared, intersects | 10.462 | 10.069 | 40.511 | 203.532 | 0.26 |
| polygon-small prepared, contains | 46.214 | 37.305 | 74.089 | 202.747 | 0.62 |
| polygon-small prepared, relate | 111.166 | 84.905 | 172.767 | 203.002 | 0.64 |

### 100 vertices, 100,000 pairs

| Workload | Blood | Zen C | GEOS | Rust `geo` | Blood / GEOS |
|---|---:|---:|---:|---:|---:|
| threads-1, intersects | 125.965 | 107.735 | 283.288 | 1073.012 | 0.44 |
| threads-1, relate | 438.294 | 349.322 | 817.668 | 3775.356 | 0.54 |
| threads-4, intersects | 32.057 | 27.915 | 97.318 | 274.484 | 0.33 |
| threads-4, relate | 114.921 | 89.493 | 257.511 | 1183.239 | 0.45 |
| threads-8, intersects | 16.720 | 14.109 | 55.194 | 140.474 | 0.30 |
| threads-8, relate | 60.314 | 45.135 | 137.386 | 604.700 | 0.44 |
| threads-12, intersects | 11.373 | 9.595 | 36.966 | 105.510 | 0.31 |
| threads-12, relate | 41.427 | 30.461 | 93.832 | 442.496 | 0.44 |
