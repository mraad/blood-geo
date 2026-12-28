# Benchmarks

Measured on 2026-12-28 with Blood 0.0.25 and GEOS 3.15.1. All rows are in the CSV files of [`results/`](../results):
`phase5-mac.csv`, `phase5-xeon-e5.csv` (Intel) and `phase5-gb10.csv` (NVIDIA GB10).

**Contents:** [Main results](#main-results) · [Machines](#machines) · [Method](#method) · [Threads](#threads) · [Where Blood is slower](#where-blood-is-slower) · [What phase 4 gained](#what-phase-4-gained) · [Memory, size and build time](#memory-size-and-build-time) · [Spread](#spread) · [Limits](#limits) · [Repeat it](#repeat-it) · [All times](#all-times-in-ms)

## Main results

A ratio is the time of Blood divided by that of the other program. Below 1, Blood is faster.

| | Apple M4 Max | Intel Xeon E5-1620 v3 | NVIDIA GB10 |
|---|---:|---:|---:|
| Faster than GEOS | 59 of 60 rows | 54 of 58 | 56 of 60 |
| Blood / GEOS, median | 0.51 | 0.53 | 0.53 |
| Blood / GEOS, lowest to highest | 0.26 to 1.03 | 0.33 to 1.27 | 0.28 to 1.50 |
| Blood / Zen C, median | 1.19 | 1.17 | 1.22 |
| Blood / Zen C, lowest to highest | 0.96 to 1.89 | 0.84 to 1.61 | 0.59 to 1.97 |

- Blood, Zen C and GEOS gave the same checksum in every row, and the three machines gave the same checksums as each other.
- Zen C has the same algorithm, so that ratio is about the language and the code. GEOS and Rust `geo` have designs of their own.
- Rust `geo` ran only on the Mac. Blood is faster in 53 of 60 rows. Rust `geo` is 1.6 to 5.4 times as fast in the other 7. It doesn't promise the answers of GEOS.

## Machines

| | Mac | xeon-e5 | gb10 |
|---|---|---|---|
| Processor | Apple M4 Max, 12 fast and 4 slow cores | Intel Xeon E5-1620 v3, 4 cores with 8 threads | NVIDIA GB10, 10 Cortex-X925 and 10 Cortex-A725 |
| System | macOS 27.3.1 | Ubuntu 22.04.5 | Ubuntu 24.04.5, in the container of `docker/Dockerfile` |
| GEOS 3.15.1 | Homebrew | built with gcc 11.4 | built with gcc 16.2 |
| Compiler of the Zen C program | the one of `zc` | gcc 11.4, `-O3` | gcc 16.2, `-O3` |
| Other work | other programs were open | none | none |

Don't compare the machines through the Zen C and GEOS columns: the compilers differ. On both Linux machines GEOS was built with
`-ffp-contract=off`, so that it has the arithmetic of the reference.

## Method

- The programs take turns on the same files, with 2 rounds. In each round a program does 2 passes to warm up and then 3 passes. The number is the smallest time.
- On Linux, `taskset` keeps each program on one fast core. The rows with threads, also those with 1 thread, aren't pinned.
- A time is for all pairs of a workload: 24 to 24,000 pairs, or 4 polygons against 1,000 points or small polygons each. Reading the file isn't included.
- "Prepared" includes the time to prepare. For Blood it also includes a copy of the polygon.
- The data are those of zenc-geo: synthetic star polygons and lines.

## Threads

100,000 pairs of polygons with 100 vertices. Time of Blood in ms, and how many times as fast as 1 thread:

| Threads | M4 Max, `intersects` | M4 Max, `relate` | Xeon, `intersects` | Xeon, `relate` | GB10, `intersects` | GB10, `relate` |
|---:|---:|---:|---:|---:|---:|---:|
| 1 | 126.0 (1.0×) | 438.3 (1.0×) | 281.5 (1.0×) | 1042.0 (1.0×) | 128.5 (1.0×) | 478.4 (1.0×) |
| 4 | 32.1 (3.9×) | 114.9 (3.8×) | 71.5 (3.9×) | 263.7 (4.0×) | 32.9 (3.9×) | 120.9 (4.0×) |
| 8 | 16.7 (7.5×) | 60.3 (7.3×) | 55.9 (5.0×) | 220.0 (4.7×) | 16.8 (7.7×) | 61.5 (7.8×) |
| 10 |  |  |  |  | 13.4 (9.6×) | 49.5 (9.7×) |
| 12 | 11.4 (11.1×) | 41.4 (10.6×) |  |  |  |  |

- The Xeon has 4 cores. Its 8 threads share them, so 8 threads gain little over 4.
- With 8 or more threads on the GB10, Zen C and GEOS lose time, probably because their equal shares of work also go to slow cores. Blood takes work in
  small pieces. Those ratios, among them the lowest one against Zen C (0.59), are about the division of work and not about geometry.

## Where Blood is slower

- **Than GEOS:** prepared calls with few vertices. The highest ratios are for `polygon-small prepared, contains` with 10 vertices: 1.03, 1.27 and 1.50.
  On the two Linux machines three more prepared rows are 1.01 to 1.18.
- **Than Zen C:** most rows, by 17 to 22 % in the median. The gap is largest with 10 vertices, up to 1.97. Blood checks indexes and overflow, and `geo` makes
  new lists in each call where Zen C uses its memory again. We didn't measure the share of each.
- **Than Rust `geo`:** plain `polygon-points` at all sizes, and three plain `intersects` rows with 10 vertices.

## What phase 4 gained

On the Mac, before and after:

| Workload | Before | After | Cause |
|---|---:|---:|---|
| Point in polygon, 10,000 vertices | 76 ms | 43 ms | vectors of 4 numbers |
| `line-polygon relate`, 10,000 vertices | 1,099 ms | 286 ms | a hash table of vertices |
| Small polygons against a polygon with 10,000 vertices, `intersects` | 184 ms | 10 ms | `Geom.prepare` |

## Memory, size and build time

Peak memory of the benchmark program with 1 pass, file included:

| | Blood | Zen C | GEOS | Rust `geo` |
|---|---:|---:|---:|---:|
| M4 Max, 100 vertices | 46 MiB | 26 MiB | 26 MiB | 29 MiB |
| M4 Max, 10,000 vertices | 124 MiB | 47 MiB | 64 MiB | 32 MiB |
| GB10, 100 vertices | 40 MiB | 29 MiB | 26 MiB | |
| GB10, 10,000 vertices | 92 MiB | 56 MiB | 71 MiB | |

Blood needs the most memory: 1.3 to 2.6 times that of Zen C and GEOS.

| On the M4 Max | |
|---|---:|
| Size of the benchmark program: Blood, Rust, Zen C | 602 KB, 561 KB, 179 KB |
| Release build of the benchmark program | 0.89 s |
| `blood check` after a change in `relate.blood` | 0.76 s |

The Zen C program calls GEOS as a shared library, which isn't in its size.

## Spread

How much the smaller time of one round is above that of the other, without the rows with threads:

| | Blood, highest | Zen C, highest | GEOS, highest | Rust `geo`, highest |
|---|---:|---:|---:|---:|
| M4 Max | 8.6 % | 10.4 % | 7.3 % | 21.5 % |
| Xeon | 37.1 % | 2.5 % | 54.4 % | |
| GB10 | 3.8 % | 3.1 % | 6.0 % | |

The median over all rows is 1.0 % or less for each program. The two high values of the Xeon are short prepared `polygon-points` rows. Ratios from 0.95 to 1.05 say little.

## Limits

- Synthetic data: real parcels, coasts and roads aren't measured.
- One machine of each kind, and only two rounds.
- Rust `geo` wasn't measured on Linux.
- Times under 1 ms are the least certain.

## Repeat it

```sh
./bench.sh 2 3                                  # Mac, about 4 minutes; the CSV is target/bench/times.csv
bench/linux.sh 2 3 "taskset -c 2" 1 4 8         # Linux, 2 to 4 minutes; its header says how to prepare it
```

## All times in ms

### Apple M4 Max

| Workload | Vertices | Blood | Zen C | GEOS | Rust `geo` | Blood / GEOS | Blood / Zen C |
|---|---:|---:|---:|---:|---:|---:|---:|
| polygon-polygon, intersects | 10 | 6.198 | 3.365 | 17.229 | 3.708 | 0.36 | 1.84 |
| polygon-polygon, intersects | 100 | 2.937 | 2.499 | 7.200 | 25.565 | 0.41 | 1.18 |
| polygon-polygon, intersects | 1,000 | 2.994 | 2.704 | 5.463 | 209.814 | 0.55 | 1.11 |
| polygon-polygon, intersects | 10,000 | 4.623 | 4.361 | 6.909 | 1060.570 | 0.67 | 1.06 |
| polygon-polygon, contains | 10 | 6.178 | 3.530 | 10.886 | 76.183 | 0.57 | 1.75 |
| polygon-polygon, contains | 100 | 1.572 | 1.305 | 4.779 | 89.495 | 0.33 | 1.20 |
| polygon-polygon, contains | 1,000 | 1.537 | 1.361 | 3.699 | 230.183 | 0.42 | 1.13 |
| polygon-polygon, contains | 10,000 | 1.682 | 1.596 | 3.422 | 913.373 | 0.49 | 1.05 |
| polygon-polygon, touches | 10 | 6.209 | 3.404 | 16.761 | 76.379 | 0.37 | 1.82 |
| polygon-polygon, touches | 100 | 2.929 | 2.483 | 7.961 | 89.150 | 0.37 | 1.18 |
| polygon-polygon, touches | 1,000 | 2.945 | 2.649 | 6.326 | 230.645 | 0.47 | 1.11 |
| polygon-polygon, touches | 10,000 | 4.553 | 4.306 | 7.966 | 912.558 | 0.57 | 1.06 |
| polygon-polygon, relate | 10 | 20.169 | 11.161 | 40.490 | 76.235 | 0.50 | 1.81 |
| polygon-polygon, relate | 100 | 10.390 | 8.113 | 20.589 | 89.377 | 0.50 | 1.28 |
| polygon-polygon, relate | 1,000 | 46.387 | 38.933 | 80.878 | 230.612 | 0.57 | 1.19 |
| polygon-polygon, relate | 10,000 | 445.411 | 367.363 | 831.935 | 912.703 | 0.54 | 1.21 |
| line-polygon, intersects | 10 | 2.781 | 1.890 | 6.981 | 1.400 | 0.40 | 1.47 |
| line-polygon, intersects | 100 | 1.660 | 1.230 | 3.204 | 9.507 | 0.52 | 1.35 |
| line-polygon, intersects | 1,000 | 1.894 | 1.621 | 2.631 | 56.465 | 0.72 | 1.17 |
| line-polygon, intersects | 10,000 | 1.410 | 1.302 | 1.865 | 645.256 | 0.76 | 1.08 |
| line-polygon, crosses | 10 | 14.098 | 9.782 | 26.489 | 50.512 | 0.53 | 1.44 |
| line-polygon, crosses | 100 | 6.243 | 5.431 | 21.191 | 74.800 | 0.29 | 1.15 |
| line-polygon, crosses | 1,000 | 15.178 | 13.298 | 35.158 | 168.373 | 0.43 | 1.14 |
| line-polygon, crosses | 10,000 | 55.792 | 48.335 | 101.609 | 491.644 | 0.55 | 1.15 |
| line-polygon, relate | 10 | 21.274 | 13.826 | 34.250 | 51.008 | 0.62 | 1.54 |
| line-polygon, relate | 100 | 11.445 | 9.924 | 24.399 | 74.920 | 0.47 | 1.15 |
| line-polygon, relate | 1,000 | 36.116 | 31.740 | 62.537 | 168.564 | 0.58 | 1.14 |
| line-polygon, relate | 10,000 | 264.765 | 229.598 | 437.663 | 491.161 | 0.60 | 1.15 |
| polygon-points, contains | 10 | 0.252 | 0.184 | 0.560 | 0.046 | 0.45 | 1.37 |
| polygon-points, contains | 100 | 0.628 | 0.527 | 1.360 | 0.295 | 0.46 | 1.19 |
| polygon-points, contains | 1,000 | 4.471 | 4.284 | 8.371 | 2.470 | 0.53 | 1.04 |
| polygon-points, contains | 10,000 | 43.097 | 42.600 | 80.585 | 26.247 | 0.53 | 1.01 |
| polygon-points prepared, contains | 10 | 0.097 | 0.089 | 0.129 | 1.456 | 0.76 | 1.09 |
| polygon-points prepared, contains | 100 | 0.169 | 0.173 | 0.269 | 2.255 | 0.63 | 0.98 |
| polygon-points prepared, contains | 1,000 | 0.845 | 0.839 | 1.845 | 7.074 | 0.46 | 1.01 |
| polygon-points prepared, contains | 10,000 | 8.524 | 8.868 | 24.380 | 107.579 | 0.35 | 0.96 |
| polygon-small, intersects | 10 | 0.663 | 0.376 | 1.715 | 0.333 | 0.39 | 1.76 |
| polygon-small, intersects | 100 | 2.122 | 1.695 | 5.780 | 4.319 | 0.37 | 1.25 |
| polygon-small, intersects | 1,000 | 16.868 | 15.540 | 37.755 | 39.797 | 0.45 | 1.09 |
| polygon-small, intersects | 10,000 | 183.916 | 172.682 | 339.782 | 377.423 | 0.54 | 1.07 |
| polygon-small prepared, intersects | 10 | 0.540 | 0.353 | 0.640 | 5.697 | 0.84 | 1.53 |
| polygon-small prepared, intersects | 100 | 0.866 | 0.581 | 1.293 | 8.838 | 0.67 | 1.49 |
| polygon-small prepared, intersects | 1,000 | 2.054 | 1.587 | 5.014 | 24.163 | 0.41 | 1.29 |
| polygon-small prepared, intersects | 10,000 | 10.462 | 10.069 | 40.511 | 203.532 | 0.26 | 1.04 |
| polygon-small prepared, contains | 10 | 0.776 | 0.496 | 0.750 | 5.496 | 1.03 | 1.56 |
| polygon-small prepared, contains | 100 | 1.243 | 0.855 | 1.408 | 8.914 | 0.88 | 1.45 |
| polygon-small prepared, contains | 1,000 | 5.700 | 4.072 | 8.117 | 24.244 | 0.70 | 1.40 |
| polygon-small prepared, contains | 10,000 | 46.214 | 37.305 | 74.089 | 202.747 | 0.62 | 1.24 |
| polygon-small prepared, relate | 10 | 1.603 | 0.846 | 2.539 | 5.453 | 0.63 | 1.89 |
| polygon-small prepared, relate | 100 | 2.627 | 1.563 | 4.227 | 8.818 | 0.62 | 1.68 |
| polygon-small prepared, relate | 1,000 | 13.315 | 9.267 | 20.302 | 23.996 | 0.66 | 1.44 |
| polygon-small prepared, relate | 10,000 | 111.166 | 84.905 | 172.767 | 203.002 | 0.64 | 1.31 |
| 1 thread, intersects | 100 | 125.965 | 107.735 | 283.288 | 1073.012 | 0.44 | 1.17 |
| 4 threads, intersects | 100 | 32.057 | 27.915 | 97.318 | 274.484 | 0.33 | 1.15 |
| 8 threads, intersects | 100 | 16.720 | 14.109 | 55.194 | 140.474 | 0.30 | 1.19 |
| 12 threads, intersects | 100 | 11.373 | 9.595 | 36.966 | 105.510 | 0.31 | 1.19 |
| 1 thread, relate | 100 | 438.294 | 349.322 | 817.668 | 3775.356 | 0.54 | 1.25 |
| 4 threads, relate | 100 | 114.921 | 89.493 | 257.511 | 1183.239 | 0.45 | 1.28 |
| 8 threads, relate | 100 | 60.314 | 45.135 | 137.386 | 604.700 | 0.44 | 1.34 |
| 12 threads, relate | 100 | 41.427 | 30.461 | 93.832 | 442.496 | 0.44 | 1.36 |

### Intel Xeon E5-1620 v3

| Workload | Vertices | Blood | Zen C | GEOS | Blood / GEOS | Blood / Zen C |
|---|---:|---:|---:|---:|---:|---:|
| polygon-polygon, intersects | 10 | 18.514 | 12.252 | 37.015 | 0.50 | 1.51 |
| polygon-polygon, intersects | 100 | 6.753 | 6.819 | 16.067 | 0.42 | 0.99 |
| polygon-polygon, intersects | 1,000 | 5.909 | 5.538 | 12.352 | 0.48 | 1.07 |
| polygon-polygon, intersects | 10,000 | 8.686 | 7.541 | 16.316 | 0.53 | 1.15 |
| polygon-polygon, contains | 10 | 19.688 | 14.650 | 26.101 | 0.75 | 1.34 |
| polygon-polygon, contains | 100 | 2.935 | 3.393 | 8.289 | 0.35 | 0.87 |
| polygon-polygon, contains | 1,000 | 2.716 | 3.130 | 7.582 | 0.36 | 0.87 |
| polygon-polygon, contains | 10,000 | 2.917 | 3.022 | 8.774 | 0.33 | 0.96 |
| polygon-polygon, touches | 10 | 19.076 | 12.667 | 38.483 | 0.50 | 1.51 |
| polygon-polygon, touches | 100 | 6.842 | 6.926 | 16.294 | 0.42 | 0.99 |
| polygon-polygon, touches | 1,000 | 5.903 | 5.541 | 10.982 | 0.54 | 1.07 |
| polygon-polygon, touches | 10,000 | 8.716 | 7.544 | 16.250 | 0.54 | 1.16 |
| polygon-polygon, relate | 10 | 57.235 | 39.960 | 94.695 | 0.60 | 1.43 |
| polygon-polygon, relate | 100 | 25.166 | 23.375 | 53.429 | 0.47 | 1.08 |
| polygon-polygon, relate | 1,000 | 113.735 | 102.895 | 232.873 | 0.49 | 1.11 |
| polygon-polygon, relate | 10,000 | 1282.346 | 1034.013 | 2860.063 | 0.45 | 1.24 |
| line-polygon, intersects | 10 | 9.763 | 7.123 | 16.609 | 0.59 | 1.37 |
| line-polygon, intersects | 100 | 4.232 | 3.243 | 7.052 | 0.60 | 1.30 |
| line-polygon, intersects | 1,000 | 4.458 | 3.066 | 5.564 | 0.80 | 1.45 |
| line-polygon, intersects | 10,000 | 3.420 | 2.325 | 3.855 | 0.89 | 1.47 |
| line-polygon, crosses | 10 | 39.813 | 28.315 | 51.666 | 0.77 | 1.41 |
| line-polygon, crosses | 100 | 15.027 | 13.787 | 35.938 | 0.42 | 1.09 |
| line-polygon, crosses | 1,000 | 35.321 | 30.129 | 58.591 | 0.60 | 1.17 |
| line-polygon, crosses | 10,000 | 136.766 | 128.122 | 223.369 | 0.61 | 1.07 |
| line-polygon, relate | 10 | 58.297 | 39.643 | 80.132 | 0.73 | 1.47 |
| line-polygon, relate | 100 | 28.281 | 24.914 | 54.131 | 0.52 | 1.14 |
| line-polygon, relate | 1,000 | 86.736 | 74.806 | 140.093 | 0.62 | 1.16 |
| line-polygon, relate | 10,000 | 685.309 | 619.335 | 1311.097 | 0.52 | 1.11 |
| polygon-points, contains | 10 | 0.665 | 0.414 | 1.606 | 0.41 | 1.61 |
| polygon-points, contains | 100 | 1.439 | 1.113 | 3.784 | 0.38 | 1.29 |
| polygon-points, contains | 1,000 | 8.355 | 7.346 | 22.469 | 0.37 | 1.14 |
| polygon-points, contains | 10,000 | 78.496 | 65.617 | 208.536 | 0.38 | 1.20 |
| polygon-points prepared, contains | 10 | 0.269 | 0.237 | 0.266 | 1.01 | 1.13 |
| polygon-points prepared, contains | 100 | 0.519 | 0.428 | 0.640 | 0.81 | 1.21 |
| polygon-points prepared, contains | 1,000 | 2.706 | 2.041 | 4.195 | 0.65 | 1.33 |
| polygon-points prepared, contains | 10,000 | 24.607 | 18.285 | 40.745 | 0.60 | 1.35 |
| polygon-small, intersects | 10 | 1.770 | 1.316 | 3.777 | 0.47 | 1.34 |
| polygon-small, intersects | 100 | 4.407 | 4.000 | 11.502 | 0.38 | 1.10 |
| polygon-small, intersects | 1,000 | 29.365 | 34.984 | 74.144 | 0.40 | 0.84 |
| polygon-small, intersects | 10,000 | 339.075 | 373.333 | 686.825 | 0.49 | 0.91 |
| polygon-small prepared, intersects | 10 | 1.510 | 1.201 | 1.470 | 1.03 | 1.26 |
| polygon-small prepared, intersects | 100 | 2.560 | 1.899 | 3.106 | 0.82 | 1.35 |
| polygon-small prepared, intersects | 1,000 | 5.624 | 4.424 | 10.583 | 0.53 | 1.27 |
| polygon-small prepared, intersects | 10,000 | 29.362 | 22.172 | 80.072 | 0.37 | 1.32 |
| polygon-small prepared, contains | 10 | 2.208 | 1.763 | 1.743 | 1.27 | 1.25 |
| polygon-small prepared, contains | 100 | 3.706 | 2.696 | 3.351 | 1.11 | 1.37 |
| polygon-small prepared, contains | 1,000 | 14.594 | 12.771 | 17.926 | 0.81 | 1.14 |
| polygon-small prepared, contains | 10,000 | 111.991 | 104.620 | 162.191 | 0.69 | 1.07 |
| polygon-small prepared, relate | 10 | 4.490 | 3.201 | 6.639 | 0.68 | 1.40 |
| polygon-small prepared, relate | 100 | 7.574 | 5.325 | 11.310 | 0.67 | 1.42 |
| polygon-small prepared, relate | 1,000 | 34.073 | 28.029 | 53.892 | 0.63 | 1.22 |
| polygon-small prepared, relate | 10,000 | 280.255 | 240.066 | 463.869 | 0.60 | 1.17 |
| 1 thread, intersects | 100 | 281.536 | 288.821 | 678.962 | 0.41 | 0.97 |
| 4 threads, intersects | 100 | 71.517 | 74.063 | 172.780 | 0.41 | 0.97 |
| 8 threads, intersects | 100 | 55.918 | 52.200 | 137.894 | 0.41 | 1.07 |
| 1 thread, relate | 100 | 1042.012 | 970.115 | 2181.478 | 0.48 | 1.07 |
| 4 threads, relate | 100 | 263.706 | 244.117 | 584.685 | 0.45 | 1.08 |
| 8 threads, relate | 100 | 220.011 | 181.484 | 483.139 | 0.46 | 1.21 |

### NVIDIA GB10

| Workload | Vertices | Blood | Zen C | GEOS | Blood / GEOS | Blood / Zen C |
|---|---:|---:|---:|---:|---:|---:|
| polygon-polygon, intersects | 10 | 6.465 | 4.074 | 13.439 | 0.48 | 1.59 |
| polygon-polygon, intersects | 100 | 3.160 | 3.281 | 7.036 | 0.45 | 0.96 |
| polygon-polygon, intersects | 1,000 | 3.044 | 3.021 | 5.644 | 0.54 | 1.01 |
| polygon-polygon, intersects | 10,000 | 4.395 | 4.183 | 8.364 | 0.53 | 1.05 |
| polygon-polygon, contains | 10 | 6.836 | 4.001 | 8.987 | 0.76 | 1.71 |
| polygon-polygon, contains | 100 | 1.530 | 1.772 | 3.785 | 0.40 | 0.86 |
| polygon-polygon, contains | 1,000 | 1.468 | 1.647 | 3.516 | 0.42 | 0.89 |
| polygon-polygon, contains | 10,000 | 1.566 | 1.647 | 4.224 | 0.37 | 0.95 |
| polygon-polygon, touches | 10 | 6.857 | 4.455 | 14.587 | 0.47 | 1.54 |
| polygon-polygon, touches | 100 | 3.141 | 3.264 | 7.120 | 0.44 | 0.96 |
| polygon-polygon, touches | 1,000 | 3.027 | 3.004 | 5.751 | 0.53 | 1.01 |
| polygon-polygon, touches | 10,000 | 4.382 | 4.119 | 7.690 | 0.57 | 1.06 |
| polygon-polygon, relate | 10 | 23.735 | 13.487 | 36.636 | 0.65 | 1.76 |
| polygon-polygon, relate | 100 | 11.567 | 10.603 | 22.961 | 0.50 | 1.09 |
| polygon-polygon, relate | 1,000 | 53.152 | 39.894 | 100.458 | 0.53 | 1.33 |
| polygon-polygon, relate | 10,000 | 669.842 | 420.853 | 1293.536 | 0.52 | 1.59 |
| line-polygon, intersects | 10 | 2.911 | 2.269 | 6.191 | 0.47 | 1.28 |
| line-polygon, intersects | 100 | 1.809 | 1.520 | 3.085 | 0.59 | 1.19 |
| line-polygon, intersects | 1,000 | 1.925 | 1.607 | 2.440 | 0.79 | 1.20 |
| line-polygon, intersects | 10,000 | 1.485 | 1.224 | 1.770 | 0.84 | 1.21 |
| line-polygon, crosses | 10 | 15.238 | 10.857 | 21.071 | 0.72 | 1.40 |
| line-polygon, crosses | 100 | 7.033 | 6.938 | 16.419 | 0.43 | 1.01 |
| line-polygon, crosses | 1,000 | 16.960 | 15.707 | 27.180 | 0.62 | 1.08 |
| line-polygon, crosses | 10,000 | 64.843 | 55.407 | 97.151 | 0.67 | 1.17 |
| line-polygon, relate | 10 | 23.413 | 15.278 | 33.006 | 0.71 | 1.53 |
| line-polygon, relate | 100 | 12.961 | 12.077 | 24.433 | 0.53 | 1.07 |
| line-polygon, relate | 1,000 | 40.942 | 34.287 | 61.777 | 0.66 | 1.19 |
| line-polygon, relate | 10,000 | 349.656 | 238.833 | 538.652 | 0.65 | 1.46 |
| polygon-points, contains | 10 | 0.235 | 0.159 | 0.647 | 0.36 | 1.47 |
| polygon-points, contains | 100 | 0.687 | 0.500 | 1.446 | 0.47 | 1.37 |
| polygon-points, contains | 1,000 | 4.824 | 3.931 | 7.468 | 0.65 | 1.23 |
| polygon-points, contains | 10,000 | 46.371 | 38.108 | 75.451 | 0.61 | 1.22 |
| polygon-points prepared, contains | 10 | 0.116 | 0.094 | 0.113 | 1.02 | 1.23 |
| polygon-points prepared, contains | 100 | 0.209 | 0.171 | 0.273 | 0.77 | 1.23 |
| polygon-points prepared, contains | 1,000 | 1.019 | 0.970 | 2.053 | 0.50 | 1.05 |
| polygon-points prepared, contains | 10,000 | 9.263 | 8.073 | 23.278 | 0.40 | 1.15 |
| polygon-small, intersects | 10 | 0.724 | 0.394 | 1.384 | 0.52 | 1.84 |
| polygon-small, intersects | 100 | 2.223 | 1.611 | 4.274 | 0.52 | 1.38 |
| polygon-small, intersects | 1,000 | 17.133 | 13.786 | 23.316 | 0.73 | 1.24 |
| polygon-small, intersects | 10,000 | 163.961 | 137.231 | 203.209 | 0.81 | 1.19 |
| polygon-small prepared, intersects | 10 | 0.636 | 0.393 | 0.541 | 1.18 | 1.62 |
| polygon-small prepared, intersects | 100 | 1.036 | 0.708 | 1.222 | 0.85 | 1.46 |
| polygon-small prepared, intersects | 1,000 | 2.305 | 1.882 | 4.792 | 0.48 | 1.22 |
| polygon-small prepared, intersects | 10,000 | 11.330 | 9.685 | 40.034 | 0.28 | 1.17 |
| polygon-small prepared, contains | 10 | 0.938 | 0.562 | 0.626 | 1.50 | 1.67 |
| polygon-small prepared, contains | 100 | 1.543 | 1.053 | 1.341 | 1.15 | 1.47 |
| polygon-small prepared, contains | 1,000 | 6.898 | 5.247 | 7.882 | 0.88 | 1.31 |
| polygon-small prepared, contains | 10,000 | 53.650 | 40.390 | 73.581 | 0.73 | 1.33 |
| polygon-small prepared, relate | 10 | 1.935 | 0.981 | 2.572 | 0.75 | 1.97 |
| polygon-small prepared, relate | 100 | 3.203 | 2.010 | 4.672 | 0.69 | 1.59 |
| polygon-small prepared, relate | 1,000 | 15.713 | 10.744 | 23.812 | 0.66 | 1.46 |
| polygon-small prepared, relate | 10,000 | 129.319 | 87.834 | 209.665 | 0.62 | 1.47 |
| 1 thread, intersects | 100 | 128.483 | 134.028 | 292.757 | 0.44 | 0.96 |
| 4 threads, intersects | 100 | 32.879 | 34.472 | 87.367 | 0.38 | 0.95 |
| 8 threads, intersects | 100 | 16.790 | 17.322 | 38.393 | 0.44 | 0.97 |
| 10 threads, intersects | 100 | 13.404 | 22.536 | 43.383 | 0.31 | 0.59 |
| 1 thread, relate | 100 | 478.370 | 432.142 | 935.650 | 0.51 | 1.11 |
| 4 threads, relate | 100 | 120.868 | 119.947 | 262.888 | 0.46 | 1.01 |
| 8 threads, relate | 100 | 61.483 | 54.804 | 125.637 | 0.49 | 1.12 |
| 10 threads, relate | 100 | 49.532 | 56.959 | 115.183 | 0.43 | 0.87 |
