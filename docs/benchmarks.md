# Benchmarks

Measured on 2026-12-28 with Blood 0.0.25 and GEOS 3.15.1. All rows are in the CSV files of [`results/`](../results):
`phase6-mac.csv`, `phase6-xeon-e5.csv` (Intel, Linux), `phase6-gb10.csv` (NVIDIA GB10) and `phase6-xeon-w.csv` (Intel, Windows). The files of phase 5 have the times before phase 6.

**Contents:** [Main results](#main-results) · [Machines](#machines) · [Method](#method) · [Join and points](#join-and-points) · [Threads](#threads) · [Where Blood is slower](#where-blood-is-slower) · [What phase 6 gained](#what-phase-6-gained) · [Memory, size and build time](#memory-size-and-build-time) · [Spread](#spread) · [Limits](#limits) · [Repeat it](#repeat-it) · [All times](#all-times-in-ms)

## Main results

A ratio is the time of Blood divided by that of the other program. Below 1, Blood is faster.

| | Apple M4 Max | Intel Xeon E5-1620 v3 | NVIDIA GB10 | Intel Xeon W-2133, Windows |
|---|---:|---:|---:|---:|
| Faster than GEOS | 60 of 60 rows | 56 of 58 rows | 58 of 60 rows | 59 of 60 rows |
| Blood / GEOS, median | 0.29 | 0.35 | 0.34 | 0.33 |
| Blood / GEOS, lowest to highest | 0.14 to 1.00 | 0.08 to 1.25 | 0.16 to 1.41 | 0.11 to 1.13 |
| Faster than Zen C | 41 of 60 rows | 38 of 58 rows | 38 of 60 rows | 42 of 60 rows |
| Blood / Zen C, median | 0.78 | 0.84 | 0.77 | 0.92 |
| Blood / Zen C, lowest to highest | 0.27 to 1.77 | 0.25 to 1.47 | 0.33 to 1.69 | 0.17 to 1.35 |

- Blood, Zen C and GEOS gave the same checksum in every row, and the four machines gave the same checksums as each other.
- Zen C has the same method, but not the improvements of phase 6. They would help it too, so its ratio doesn't compare the languages alone.
- Rust `geo` ran only on the Mac. It is faster in 4 of 60 rows, all with 10 vertices. It doesn't promise the answers of GEOS.

## Machines

| | Mac | xeon-e5 | gb10 | xeon-w |
|---|---|---|---|---|
| Processor | Apple M4 Max, 12 fast and 4 slow cores | Intel Xeon E5-1620 v3, 4 cores with 8 threads | NVIDIA GB10, 10 Cortex-X925 and 10 Cortex-A725 | Intel Xeon W-2133, 6 cores with 12 threads |
| System | macOS 27.3.1 | Ubuntu 22.04.5 | Ubuntu 24.04.5, in the container of `docker/Dockerfile` | Windows 11 Enterprise, build 26200 |
| GEOS 3.15.1 | Homebrew | built with gcc 11.4 | built with gcc 16.2 | built with clang-cl 21.1.8 |
| Compiler of the Zen C program | the one of `zc` | gcc 11.4, `-O3` | gcc 16.2, `-O3` | Clang 21.1.8, `-O3` |
| Other work | other programs were open | none | none | system services |

Don't compare the machines through the Zen C and GEOS columns: the compilers differ. On the Linux and Windows machines GEOS was built with
`-ffp-contract=off`, so that it has the arithmetic of the reference.

## Method

- The programs take turns on the same files, with 2 rounds. In each round a program does 2 passes to warm up and then 3 passes. The number is the smallest time.
- On Linux, `taskset` keeps each program on one fast core, and on Windows `start /affinity` does. The rows with threads, also those with 1 thread, aren't pinned.
- A time is for all pairs of a workload: 24 to 24,000 pairs, or 4 polygons against 1,000 points or small polygons each. Reading the file isn't included.
- "Prepared" includes the time to prepare. For Blood it also includes a copy of the polygon.
- The data are those of zenc-geo: synthetic star polygons and lines.

## Join and points

20,000 points and a grid of 2,500 star polygons with 100 vertices. "One zone" is one such polygon over the whole grid, prepared. Time in ms for all
points, one thread:

| Workload | M4 Max | Xeon E5 | GB10 | Xeon W, Windows |
|---|---:|---:|---:|---:|
| join of every pair | 354.34 | 1008.30 | 277.43 | 741.25 |
| join | 4.66 | 12.45 | 5.80 | 14.36 |
| build points | 0.79 | 1.67 | 0.72 | 1.94 |
| one zone | 0.43 | 1.31 | 0.42 | 1.34 |
| one zone contains_point | 0.35 | 1.20 | 0.37 | 1.10 |

- `geo.join` includes the time to make its tree. It found the same 9,043 pairs as the test of every pair.
- `contains_point` saves most where the points aren't geometries yet: then the row "build points" is saved too.

## Threads

100,000 pairs of polygons with 100 vertices. Time of Blood in ms, and how many times as fast as 1 thread:

| Threads | M4 Max, `intersects` | M4 Max, `relate` | Xeon E5, `intersects` | Xeon E5, `relate` | GB10, `intersects` | GB10, `relate` | Xeon W, `intersects` | Xeon W, `relate` |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 1 | 68.1 (1.0×) | 276.2 (1.0×) | 202.6 (1.0×) | 754.3 (1.0×) | 78.4 (1.0×) | 317.6 (1.0×) | 213.1 (1.0×) | 752.3 (1.0×) |
| 4 | 17.8 (3.8×) | 75.9 (3.6×) | 56.8 (3.6×) | 196.6 (3.8×) | 19.3 (4.1×) | 82.0 (3.9×) | 53.8 (4.0×) | 199.3 (3.8×) |
| 6 |  |  |  |  |  |  | 35.5 (6.0×) | 133.6 (5.6×) |
| 8 | 9.2 (7.4×) | 40.1 (6.9×) | 41.0 (4.9×) | 160.9 (4.7×) | 10.1 (7.7×) | 43.2 (7.3×) |  |  |
| 10 |  |  |  |  | 9.5 (8.3×) | 35.6 (8.9×) |  |  |
| 12 | 6.7 (10.2×) | 29.1 (9.5×) |  |  |  |  | 27.6 (7.7×) | 107.2 (7.0×) |

- The Xeon E5 has 4 cores. Its 8 threads share them, so 8 threads gain little over 4.
- With 8 or more threads on the GB10, Zen C and GEOS lose time, probably because their equal shares of work also go to slow cores. Blood takes work in
  small pieces. Those ratios are about the division of work and not about geometry.

## Where Blood is slower

- **Than GEOS:** some prepared calls with 10 vertices. On the Linux machines these are `intersects` and `contains` of `polygon-small`, on Windows
  `contains` of `polygon-points`. They take 0.07 to 0.54 µs each.
- **Than Zen C:** a third of the rows, most of them with 10 vertices. Blood checks indexes and overflow, and `geo` makes new lists in each call, about 11 for a
  small `relate`, where Zen C uses its memory again. We didn't measure the share of each.
- **Than Rust `geo`:** four plain rows with 10 vertices, by a factor of up to 2.
- **Loading** takes about 3 to 25 % longer (two measurements) than before phase 6, because the direction of each ring is now found once at the start and not in each call.

## What phase 6 gained

Geometric mean of the time after divided by the time before, rows with one thread. Windows has no times from before:

| Vertices | Apple M4 Max | Intel Xeon E5-1620 v3 | NVIDIA GB10 |
|---:|---:|---:|---:|
| 10 | 0.86 | 0.86 | 0.82 |
| 100 | 0.66 | 0.74 | 0.68 |
| 1,000 | 0.56 | 0.63 | 0.58 |
| 10,000 | 0.54 | 0.61 | 0.54 |
| All | 0.64 | 0.70 | 0.65 |

| Change | Effect in a test of that change alone, on the Mac |
|---|---|
| The tree over the edges of a pair needs no sort | 17 % less time on average, up to 58 % |
| The direction of a ring is kept | plain polygon `contains`, from 100 vertices: about 35 % less |
| Blocks of 16 edges above or below the ray are left out | point in polygon: 65 % less with 1,000 vertices, 73 % with 10,000 |
| A point in a plain polygon doesn't need the engine | 61 % less with 10 vertices, 27 % with 100 |
| Nodes that can't change the matrix are left out | polygon `relate`: 26 % less from 1,000 vertices |
| The text of the matrix is one allocation | small `relate` calls: 4 to 10 % less |

[phase4.md](../results/phase4.md) has the gains of phase 4.

## Memory, size and build time

Peak memory of the benchmark program with 1 pass, file included:

| | Blood | Zen C | GEOS | Rust `geo` |
|---|---:|---:|---:|---:|
| M4 Max, 100 vertices | 48 MiB | 26 MiB | 26 MiB | 29 MiB |
| M4 Max, 10,000 vertices | 128 MiB | 47 MiB | 64 MiB | 32 MiB |
| GB10, 100 vertices | 41 MiB | 29 MiB | 26 MiB | |
| GB10, 10,000 vertices | 93 MiB | 56 MiB | 71 MiB | |
| Windows, 100 vertices | 46 MiB | 31 MiB | 28 MiB | |
| Windows, 10,000 vertices | 86 MiB | 66 MiB | 75 MiB | |

Blood needs the most memory: 1.1 to 2.7 times that of Zen C and GEOS.

| On the M4 Max | |
|---|---:|
| Size of the benchmark program: Blood, Rust, Zen C | 636 KB, 561 KB, 179 KB |
| Release build of the benchmark program, in phase 4 | 0.89 s |
| `blood check` after a change in `relate.blood`, in phase 4 | 0.76 s |

The Zen C program calls GEOS as a shared library, which isn't in its size.

## Spread

How much the smaller time of one round is above that of the other, highest value without the rows with threads:

| | Blood | Zen C | GEOS | Rust `geo` |
|---|---:|---:|---:|---:|
| Apple M4 Max | 15.9 % | 18.5 % | 7.3 % | 5.7 % |
| Intel Xeon E5-1620 v3 | 3.6 % | 4.4 % | 12.7 % |  |
| NVIDIA GB10 | 6.1 % | 2.7 % | 5.4 % |  |
| Intel Xeon W-2133, Windows | 5.0 % | 6.6 % | 398.9 % |  |

The 399 % on Windows comes from one GEOS process. In the first round its plain calls with 10 vertices took 1.4 to 5 times as long. Four more runs agreed
with the second round, which is the one in the tables. We didn't look for the cause.

Ratios from 0.95 to 1.05 say little.

## Limits

- Synthetic data: real parcels, coasts and roads aren't measured.
- One machine of each kind, and only two rounds.
- Rust `geo` wasn't measured on Linux and Windows.
- Times under 1 ms are the least certain.

## Repeat it

```sh
./bench.sh 2 3                                  # Mac, about 4 minutes; the CSV is target/bench/times.csv
bench/linux.sh 2 3 "taskset -c 2" 1 4 8         # Linux, 2 to 4 minutes; its header says how to prepare it
bench\windows.ps1 2 3 4 1 4 6 12                # Windows, about 4 minutes; the same
```

## All times in ms

### Apple M4 Max

| Workload | Vertices | Blood | Zen C | GEOS | Rust `geo` | Blood / GEOS | Blood / Zen C |
|---|---:|---:|---:|---:|---:|---:|---:|
| polygon-polygon, intersects | 10 | 5.748 | 3.537 | 16.986 | 3.775 | 0.34 | 1.62 |
| polygon-polygon, intersects | 100 | 1.558 | 2.519 | 6.840 | 25.930 | 0.23 | 0.62 |
| polygon-polygon, intersects | 1,000 | 1.291 | 2.686 | 5.195 | 212.240 | 0.25 | 0.48 |
| polygon-polygon, intersects | 10,000 | 1.814 | 4.459 | 6.694 | 1068.459 | 0.27 | 0.41 |
| polygon-polygon, contains | 10 | 5.982 | 3.727 | 11.385 | 77.657 | 0.53 | 1.61 |
| polygon-polygon, contains | 100 | 0.975 | 1.321 | 4.909 | 90.728 | 0.20 | 0.74 |
| polygon-polygon, contains | 1,000 | 0.971 | 1.364 | 3.814 | 233.003 | 0.25 | 0.71 |
| polygon-polygon, contains | 10,000 | 1.084 | 1.601 | 3.531 | 924.118 | 0.31 | 0.68 |
| polygon-polygon, touches | 10 | 5.845 | 3.521 | 17.002 | 76.799 | 0.34 | 1.66 |
| polygon-polygon, touches | 100 | 1.663 | 2.493 | 8.140 | 91.091 | 0.20 | 0.67 |
| polygon-polygon, touches | 1,000 | 1.278 | 2.656 | 6.500 | 232.324 | 0.20 | 0.48 |
| polygon-polygon, touches | 10,000 | 1.766 | 4.396 | 8.184 | 922.293 | 0.22 | 0.40 |
| polygon-polygon, relate | 10 | 16.997 | 11.525 | 40.251 | 77.146 | 0.42 | 1.47 |
| polygon-polygon, relate | 100 | 6.397 | 8.189 | 23.002 | 89.790 | 0.28 | 0.78 |
| polygon-polygon, relate | 1,000 | 29.709 | 39.412 | 87.028 | 232.507 | 0.34 | 0.75 |
| polygon-polygon, relate | 10,000 | 289.310 | 373.780 | 890.358 | 923.736 | 0.32 | 0.77 |
| line-polygon, intersects | 10 | 2.799 | 2.001 | 6.909 | 1.407 | 0.41 | 1.40 |
| line-polygon, intersects | 100 | 0.906 | 1.369 | 3.104 | 9.587 | 0.29 | 0.66 |
| line-polygon, intersects | 1,000 | 0.647 | 1.558 | 2.581 | 57.210 | 0.25 | 0.42 |
| line-polygon, intersects | 10,000 | 0.373 | 1.352 | 1.882 | 648.904 | 0.20 | 0.28 |
| line-polygon, crosses | 10 | 11.093 | 10.248 | 22.732 | 50.745 | 0.49 | 1.08 |
| line-polygon, crosses | 100 | 3.881 | 5.552 | 17.427 | 75.464 | 0.22 | 0.70 |
| line-polygon, crosses | 1,000 | 8.126 | 13.502 | 31.919 | 170.956 | 0.25 | 0.60 |
| line-polygon, crosses | 10,000 | 34.968 | 49.438 | 100.013 | 496.101 | 0.35 | 0.71 |
| line-polygon, relate | 10 | 16.582 | 14.221 | 40.978 | 50.859 | 0.40 | 1.17 |
| line-polygon, relate | 100 | 7.353 | 10.105 | 29.720 | 75.820 | 0.25 | 0.73 |
| line-polygon, relate | 1,000 | 24.246 | 31.994 | 67.738 | 170.079 | 0.36 | 0.76 |
| line-polygon, relate | 10,000 | 192.195 | 232.567 | 448.225 | 499.734 | 0.43 | 0.83 |
| polygon-points, contains | 10 | 0.098 | 0.189 | 0.563 | 0.048 | 0.17 | 0.52 |
| polygon-points, contains | 100 | 0.285 | 0.534 | 1.368 | 0.301 | 0.21 | 0.53 |
| polygon-points, contains | 1,000 | 1.385 | 4.346 | 8.452 | 2.472 | 0.16 | 0.32 |
| polygon-points, contains | 10,000 | 11.702 | 43.000 | 81.230 | 26.823 | 0.14 | 0.27 |
| polygon-points prepared, contains | 10 | 0.093 | 0.088 | 0.128 | 1.443 | 0.73 | 1.06 |
| polygon-points prepared, contains | 100 | 0.155 | 0.177 | 0.275 | 2.440 | 0.56 | 0.88 |
| polygon-points prepared, contains | 1,000 | 0.684 | 0.827 | 1.882 | 7.095 | 0.36 | 0.83 |
| polygon-points prepared, contains | 10,000 | 6.160 | 8.953 | 24.571 | 109.016 | 0.25 | 0.69 |
| polygon-small, intersects | 10 | 0.680 | 0.384 | 1.696 | 0.336 | 0.40 | 1.77 |
| polygon-small, intersects | 100 | 1.358 | 1.730 | 5.794 | 4.421 | 0.23 | 0.78 |
| polygon-small, intersects | 1,000 | 7.286 | 15.544 | 38.101 | 40.481 | 0.19 | 0.47 |
| polygon-small, intersects | 10,000 | 83.278 | 174.692 | 344.332 | 384.585 | 0.24 | 0.48 |
| polygon-small prepared, intersects | 10 | 0.528 | 0.363 | 0.638 | 5.594 | 0.83 | 1.45 |
| polygon-small prepared, intersects | 100 | 0.812 | 0.589 | 1.307 | 9.139 | 0.62 | 1.38 |
| polygon-small prepared, intersects | 1,000 | 1.764 | 1.576 | 5.091 | 24.745 | 0.35 | 1.12 |
| polygon-small prepared, intersects | 10,000 | 9.205 | 10.208 | 40.788 | 210.364 | 0.23 | 0.90 |
| polygon-small prepared, contains | 10 | 0.762 | 0.502 | 0.765 | 5.519 | 1.00 | 1.52 |
| polygon-small prepared, contains | 100 | 1.105 | 0.862 | 1.420 | 9.053 | 0.78 | 1.28 |
| polygon-small prepared, contains | 1,000 | 4.850 | 4.120 | 8.172 | 24.544 | 0.59 | 1.18 |
| polygon-small prepared, contains | 10,000 | 38.705 | 37.737 | 74.536 | 210.155 | 0.52 | 1.03 |
| polygon-small prepared, relate | 10 | 1.380 | 0.874 | 2.640 | 5.482 | 0.52 | 1.58 |
| polygon-small prepared, relate | 100 | 2.088 | 1.587 | 4.232 | 9.058 | 0.49 | 1.32 |
| polygon-small prepared, relate | 1,000 | 9.901 | 9.350 | 20.499 | 24.480 | 0.48 | 1.06 |
| polygon-small prepared, relate | 10,000 | 79.738 | 85.850 | 176.533 | 212.158 | 0.45 | 0.93 |
| 1 thread, intersects | 100 | 68.093 | 109.639 | 286.396 | 1079.484 | 0.24 | 0.62 |
| 4 threads, intersects | 100 | 17.809 | 28.301 | 98.951 | 276.075 | 0.18 | 0.63 |
| 8 threads, intersects | 100 | 9.247 | 14.281 | 54.208 | 147.810 | 0.17 | 0.65 |
| 12 threads, intersects | 100 | 6.663 | 12.143 | 42.863 | 118.075 | 0.16 | 0.55 |
| 1 thread, relate | 100 | 276.220 | 352.391 | 826.386 | 3783.625 | 0.33 | 0.78 |
| 4 threads, relate | 100 | 75.915 | 89.803 | 255.432 | 1177.002 | 0.30 | 0.85 |
| 8 threads, relate | 100 | 40.142 | 45.421 | 137.864 | 606.283 | 0.29 | 0.88 |
| 12 threads, relate | 100 | 29.107 | 34.691 | 103.372 | 474.505 | 0.28 | 0.84 |

### Intel Xeon E5-1620 v3

| Workload | Vertices | Blood | Zen C | GEOS | Blood / GEOS | Blood / Zen C |
|---|---:|---:|---:|---:|---:|---:|
| polygon-polygon, intersects | 10 | 17.696 | 12.240 | 36.846 | 0.48 | 1.45 |
| polygon-polygon, intersects | 100 | 4.807 | 6.892 | 16.131 | 0.30 | 0.70 |
| polygon-polygon, intersects | 1,000 | 3.405 | 5.527 | 12.276 | 0.28 | 0.62 |
| polygon-polygon, intersects | 10,000 | 4.118 | 7.540 | 16.233 | 0.25 | 0.55 |
| polygon-polygon, contains | 10 | 17.992 | 14.613 | 26.185 | 0.69 | 1.23 |
| polygon-polygon, contains | 100 | 2.552 | 3.424 | 8.936 | 0.29 | 0.75 |
| polygon-polygon, contains | 1,000 | 2.299 | 3.130 | 7.566 | 0.30 | 0.73 |
| polygon-polygon, contains | 10,000 | 2.486 | 3.062 | 8.756 | 0.28 | 0.81 |
| polygon-polygon, touches | 10 | 18.586 | 12.646 | 38.195 | 0.49 | 1.47 |
| polygon-polygon, touches | 100 | 4.907 | 6.930 | 16.310 | 0.30 | 0.71 |
| polygon-polygon, touches | 1,000 | 3.407 | 5.532 | 10.891 | 0.31 | 0.62 |
| polygon-polygon, touches | 10,000 | 4.158 | 7.560 | 16.126 | 0.26 | 0.55 |
| polygon-polygon, relate | 10 | 48.949 | 39.969 | 94.112 | 0.52 | 1.22 |
| polygon-polygon, relate | 100 | 17.955 | 23.376 | 54.535 | 0.33 | 0.77 |
| polygon-polygon, relate | 1,000 | 71.702 | 102.956 | 232.328 | 0.31 | 0.70 |
| polygon-polygon, relate | 10,000 | 878.343 | 1036.034 | 2858.251 | 0.31 | 0.85 |
| line-polygon, intersects | 10 | 9.516 | 7.114 | 16.504 | 0.58 | 1.34 |
| line-polygon, intersects | 100 | 2.502 | 3.346 | 7.079 | 0.35 | 0.75 |
| line-polygon, intersects | 1,000 | 1.821 | 3.055 | 5.447 | 0.33 | 0.60 |
| line-polygon, intersects | 10,000 | 1.038 | 2.298 | 3.866 | 0.27 | 0.45 |
| line-polygon, crosses | 10 | 33.122 | 28.359 | 51.269 | 0.65 | 1.17 |
| line-polygon, crosses | 100 | 11.038 | 13.883 | 35.642 | 0.31 | 0.80 |
| line-polygon, crosses | 1,000 | 20.689 | 30.061 | 58.457 | 0.35 | 0.69 |
| line-polygon, crosses | 10,000 | 91.960 | 127.603 | 225.004 | 0.41 | 0.72 |
| line-polygon, relate | 10 | 48.886 | 39.605 | 79.492 | 0.61 | 1.23 |
| line-polygon, relate | 100 | 21.239 | 24.973 | 54.014 | 0.39 | 0.85 |
| line-polygon, relate | 1,000 | 62.317 | 74.799 | 139.757 | 0.45 | 0.83 |
| line-polygon, relate | 10,000 | 564.682 | 618.974 | 1311.837 | 0.43 | 0.91 |
| polygon-points, contains | 10 | 0.241 | 0.413 | 1.605 | 0.15 | 0.58 |
| polygon-points, contains | 100 | 0.511 | 1.107 | 3.780 | 0.14 | 0.46 |
| polygon-points, contains | 1,000 | 1.995 | 7.326 | 22.450 | 0.09 | 0.27 |
| polygon-points, contains | 10,000 | 16.168 | 65.638 | 208.515 | 0.08 | 0.25 |
| polygon-points prepared, contains | 10 | 0.265 | 0.239 | 0.266 | 1.00 | 1.11 |
| polygon-points prepared, contains | 100 | 0.474 | 0.427 | 0.636 | 0.75 | 1.11 |
| polygon-points prepared, contains | 1,000 | 2.291 | 2.039 | 4.161 | 0.55 | 1.12 |
| polygon-points prepared, contains | 10,000 | 19.689 | 18.224 | 40.690 | 0.48 | 1.08 |
| polygon-small, intersects | 10 | 1.668 | 1.309 | 3.766 | 0.44 | 1.27 |
| polygon-small, intersects | 100 | 3.666 | 4.005 | 11.520 | 0.32 | 0.92 |
| polygon-small, intersects | 1,000 | 20.260 | 34.950 | 74.236 | 0.27 | 0.58 |
| polygon-small, intersects | 10,000 | 236.929 | 373.215 | 686.154 | 0.35 | 0.63 |
| polygon-small prepared, intersects | 10 | 1.484 | 1.199 | 1.457 | 1.02 | 1.24 |
| polygon-small prepared, intersects | 100 | 2.423 | 1.901 | 3.100 | 0.78 | 1.27 |
| polygon-small prepared, intersects | 1,000 | 5.101 | 4.412 | 10.681 | 0.48 | 1.16 |
| polygon-small prepared, intersects | 10,000 | 27.054 | 22.121 | 80.028 | 0.34 | 1.22 |
| polygon-small prepared, contains | 10 | 2.171 | 1.764 | 1.740 | 1.25 | 1.23 |
| polygon-small prepared, contains | 100 | 3.262 | 2.698 | 3.383 | 0.96 | 1.21 |
| polygon-small prepared, contains | 1,000 | 12.688 | 12.748 | 18.354 | 0.69 | 1.00 |
| polygon-small prepared, contains | 10,000 | 99.448 | 104.207 | 158.611 | 0.63 | 0.95 |
| polygon-small prepared, relate | 10 | 3.952 | 3.197 | 6.616 | 0.60 | 1.24 |
| polygon-small prepared, relate | 100 | 6.203 | 5.323 | 11.447 | 0.54 | 1.17 |
| polygon-small prepared, relate | 1,000 | 25.255 | 27.965 | 53.843 | 0.47 | 0.90 |
| polygon-small prepared, relate | 10,000 | 201.587 | 239.927 | 462.889 | 0.44 | 0.84 |
| 1 thread, intersects | 100 | 202.641 | 288.539 | 681.039 | 0.30 | 0.70 |
| 4 threads, intersects | 100 | 56.821 | 74.017 | 172.263 | 0.33 | 0.77 |
| 8 threads, intersects | 100 | 40.989 | 52.200 | 138.443 | 0.30 | 0.79 |
| 1 thread, relate | 100 | 754.294 | 970.097 | 2156.205 | 0.35 | 0.78 |
| 4 threads, relate | 100 | 196.587 | 244.626 | 576.888 | 0.34 | 0.80 |
| 8 threads, relate | 100 | 160.879 | 181.348 | 483.074 | 0.33 | 0.89 |

### NVIDIA GB10

| Workload | Vertices | Blood | Zen C | GEOS | Blood / GEOS | Blood / Zen C |
|---|---:|---:|---:|---:|---:|---:|
| polygon-polygon, intersects | 10 | 5.645 | 4.104 | 13.215 | 0.43 | 1.38 |
| polygon-polygon, intersects | 100 | 1.932 | 3.273 | 7.022 | 0.28 | 0.59 |
| polygon-polygon, intersects | 1,000 | 1.479 | 3.020 | 5.702 | 0.26 | 0.49 |
| polygon-polygon, intersects | 10,000 | 1.738 | 4.135 | 8.297 | 0.21 | 0.42 |
| polygon-polygon, contains | 10 | 5.913 | 4.033 | 8.924 | 0.66 | 1.47 |
| polygon-polygon, contains | 100 | 1.075 | 1.762 | 3.757 | 0.29 | 0.61 |
| polygon-polygon, contains | 1,000 | 0.968 | 1.655 | 3.530 | 0.27 | 0.59 |
| polygon-polygon, contains | 10,000 | 1.025 | 1.644 | 4.229 | 0.24 | 0.62 |
| polygon-polygon, touches | 10 | 6.059 | 4.426 | 14.419 | 0.42 | 1.37 |
| polygon-polygon, touches | 100 | 1.855 | 3.234 | 7.085 | 0.26 | 0.57 |
| polygon-polygon, touches | 1,000 | 1.460 | 2.994 | 5.763 | 0.25 | 0.49 |
| polygon-polygon, touches | 10,000 | 1.710 | 4.122 | 7.714 | 0.22 | 0.41 |
| polygon-polygon, relate | 10 | 18.953 | 13.372 | 36.309 | 0.52 | 1.42 |
| polygon-polygon, relate | 100 | 7.558 | 10.592 | 22.629 | 0.33 | 0.71 |
| polygon-polygon, relate | 1,000 | 34.069 | 39.882 | 98.893 | 0.34 | 0.85 |
| polygon-polygon, relate | 10,000 | 389.933 | 419.974 | 1301.536 | 0.30 | 0.93 |
| line-polygon, intersects | 10 | 2.612 | 2.228 | 6.080 | 0.43 | 1.17 |
| line-polygon, intersects | 100 | 1.025 | 1.515 | 3.069 | 0.33 | 0.68 |
| line-polygon, intersects | 1,000 | 0.736 | 1.599 | 2.452 | 0.30 | 0.46 |
| line-polygon, intersects | 10,000 | 0.405 | 1.217 | 1.755 | 0.23 | 0.33 |
| line-polygon, crosses | 10 | 11.422 | 10.960 | 20.449 | 0.56 | 1.04 |
| line-polygon, crosses | 100 | 4.477 | 6.944 | 16.210 | 0.28 | 0.64 |
| line-polygon, crosses | 1,000 | 9.169 | 15.693 | 27.162 | 0.34 | 0.58 |
| line-polygon, crosses | 10,000 | 40.267 | 55.377 | 96.545 | 0.42 | 0.73 |
| line-polygon, relate | 10 | 17.149 | 15.225 | 32.473 | 0.53 | 1.13 |
| line-polygon, relate | 100 | 8.473 | 12.080 | 24.042 | 0.35 | 0.70 |
| line-polygon, relate | 1,000 | 27.043 | 34.252 | 61.340 | 0.44 | 0.79 |
| line-polygon, relate | 10,000 | 225.491 | 239.704 | 536.914 | 0.42 | 0.94 |
| polygon-points, contains | 10 | 0.102 | 0.160 | 0.649 | 0.16 | 0.64 |
| polygon-points, contains | 100 | 0.298 | 0.500 | 1.406 | 0.21 | 0.60 |
| polygon-points, contains | 1,000 | 1.460 | 3.929 | 7.449 | 0.20 | 0.37 |
| polygon-points, contains | 10,000 | 12.765 | 37.989 | 75.054 | 0.17 | 0.34 |
| polygon-points prepared, contains | 10 | 0.106 | 0.093 | 0.109 | 0.97 | 1.15 |
| polygon-points prepared, contains | 100 | 0.203 | 0.172 | 0.270 | 0.75 | 1.18 |
| polygon-points prepared, contains | 1,000 | 0.844 | 0.976 | 2.050 | 0.41 | 0.86 |
| polygon-points prepared, contains | 10,000 | 6.975 | 8.076 | 23.239 | 0.30 | 0.86 |
| polygon-small, intersects | 10 | 0.674 | 0.400 | 1.375 | 0.49 | 1.69 |
| polygon-small, intersects | 100 | 1.449 | 1.617 | 4.295 | 0.34 | 0.90 |
| polygon-small, intersects | 1,000 | 8.249 | 13.780 | 23.326 | 0.35 | 0.60 |
| polygon-small, intersects | 10,000 | 71.984 | 137.248 | 204.174 | 0.35 | 0.52 |
| polygon-small prepared, intersects | 10 | 0.604 | 0.393 | 0.532 | 1.14 | 1.54 |
| polygon-small prepared, intersects | 100 | 0.950 | 0.707 | 1.214 | 0.78 | 1.34 |
| polygon-small prepared, intersects | 1,000 | 2.035 | 1.874 | 4.775 | 0.43 | 1.09 |
| polygon-small prepared, intersects | 10,000 | 10.127 | 9.698 | 40.031 | 0.25 | 1.04 |
| polygon-small prepared, contains | 10 | 0.890 | 0.559 | 0.630 | 1.41 | 1.59 |
| polygon-small prepared, contains | 100 | 1.328 | 1.057 | 1.345 | 0.99 | 1.26 |
| polygon-small prepared, contains | 1,000 | 5.813 | 5.249 | 7.884 | 0.74 | 1.11 |
| polygon-small prepared, contains | 10,000 | 45.812 | 40.359 | 73.285 | 0.63 | 1.14 |
| polygon-small prepared, relate | 10 | 1.584 | 0.973 | 2.554 | 0.62 | 1.63 |
| polygon-small prepared, relate | 100 | 2.507 | 2.008 | 4.660 | 0.54 | 1.25 |
| polygon-small prepared, relate | 1,000 | 11.602 | 10.748 | 23.416 | 0.50 | 1.08 |
| polygon-small prepared, relate | 10,000 | 94.312 | 87.803 | 211.728 | 0.45 | 1.07 |
| 1 thread, intersects | 100 | 78.432 | 137.274 | 294.518 | 0.27 | 0.57 |
| 4 threads, intersects | 100 | 19.312 | 34.544 | 75.994 | 0.25 | 0.56 |
| 8 threads, intersects | 100 | 10.136 | 28.024 | 49.930 | 0.20 | 0.36 |
| 10 threads, intersects | 100 | 9.458 | 22.603 | 43.154 | 0.22 | 0.42 |
| 1 thread, relate | 100 | 317.604 | 439.698 | 954.715 | 0.33 | 0.72 |
| 4 threads, relate | 100 | 82.009 | 109.229 | 248.258 | 0.33 | 0.75 |
| 8 threads, relate | 100 | 43.232 | 54.917 | 125.374 | 0.34 | 0.79 |
| 10 threads, relate | 100 | 35.596 | 59.979 | 117.124 | 0.30 | 0.59 |

### Intel Xeon W-2133, Windows

| Workload | Vertices | Blood | Zen C | GEOS | Blood / GEOS | Blood / Zen C |
|---|---:|---:|---:|---:|---:|---:|
| polygon-polygon, intersects | 10 | 19.174 | 15.254 | 61.922 | 0.31 | 1.26 |
| polygon-polygon, intersects | 100 | 5.245 | 5.678 | 18.059 | 0.29 | 0.92 |
| polygon-polygon, intersects | 1,000 | 3.511 | 4.811 | 11.446 | 0.31 | 0.73 |
| polygon-polygon, intersects | 10,000 | 4.149 | 7.013 | 22.290 | 0.19 | 0.59 |
| polygon-polygon, contains | 10 | 18.011 | 14.987 | 41.224 | 0.44 | 1.20 |
| polygon-polygon, contains | 100 | 2.714 | 2.568 | 10.249 | 0.26 | 1.06 |
| polygon-polygon, contains | 1,000 | 2.405 | 2.452 | 5.788 | 0.42 | 0.98 |
| polygon-polygon, contains | 10,000 | 2.510 | 2.564 | 11.611 | 0.22 | 0.98 |
| polygon-polygon, touches | 10 | 21.487 | 17.134 | 63.335 | 0.34 | 1.25 |
| polygon-polygon, touches | 100 | 5.328 | 5.512 | 17.626 | 0.30 | 0.97 |
| polygon-polygon, touches | 1,000 | 3.392 | 4.801 | 10.934 | 0.31 | 0.71 |
| polygon-polygon, touches | 10,000 | 4.151 | 7.003 | 22.591 | 0.18 | 0.59 |
| polygon-polygon, relate | 10 | 50.192 | 40.926 | 131.615 | 0.38 | 1.23 |
| polygon-polygon, relate | 100 | 18.076 | 19.751 | 51.552 | 0.35 | 0.92 |
| polygon-polygon, relate | 1,000 | 73.320 | 111.198 | 223.654 | 0.33 | 0.66 |
| polygon-polygon, relate | 10,000 | 902.750 | 1225.533 | 2936.291 | 0.31 | 0.74 |
| line-polygon, intersects | 10 | 10.319 | 9.572 | 28.990 | 0.36 | 1.08 |
| line-polygon, intersects | 100 | 2.622 | 3.162 | 8.563 | 0.31 | 0.83 |
| line-polygon, intersects | 1,000 | 1.724 | 3.102 | 5.449 | 0.32 | 0.56 |
| line-polygon, intersects | 10,000 | 2.585 | 2.431 | 4.197 | 0.62 | 1.06 |
| line-polygon, crosses | 10 | 32.728 | 29.877 | 77.828 | 0.42 | 1.10 |
| line-polygon, crosses | 100 | 11.746 | 12.235 | 43.897 | 0.27 | 0.96 |
| line-polygon, crosses | 1,000 | 21.751 | 28.399 | 71.415 | 0.30 | 0.77 |
| line-polygon, crosses | 10,000 | 100.740 | 136.445 | 263.332 | 0.38 | 0.74 |
| line-polygon, relate | 10 | 51.053 | 42.818 | 117.913 | 0.43 | 1.19 |
| line-polygon, relate | 100 | 22.311 | 22.623 | 63.250 | 0.35 | 0.99 |
| line-polygon, relate | 1,000 | 63.043 | 73.852 | 158.483 | 0.40 | 0.85 |
| line-polygon, relate | 10,000 | 599.290 | 679.339 | 1396.850 | 0.43 | 0.88 |
| polygon-points, contains | 10 | 0.266 | 0.512 | 2.234 | 0.12 | 0.52 |
| polygon-points, contains | 100 | 0.504 | 1.298 | 3.965 | 0.13 | 0.39 |
| polygon-points, contains | 1,000 | 1.740 | 8.705 | 15.522 | 0.11 | 0.20 |
| polygon-points, contains | 10,000 | 13.961 | 84.111 | 129.072 | 0.11 | 0.17 |
| polygon-points prepared, contains | 10 | 0.282 | 0.335 | 0.250 | 1.13 | 0.84 |
| polygon-points prepared, contains | 100 | 0.476 | 0.592 | 0.671 | 0.71 | 0.80 |
| polygon-points prepared, contains | 1,000 | 2.237 | 2.779 | 4.753 | 0.47 | 0.80 |
| polygon-points prepared, contains | 10,000 | 23.567 | 28.876 | 45.418 | 0.52 | 0.82 |
| polygon-small, intersects | 10 | 1.579 | 1.172 | 6.354 | 0.25 | 1.35 |
| polygon-small, intersects | 100 | 3.656 | 3.640 | 15.657 | 0.23 | 1.00 |
| polygon-small, intersects | 1,000 | 23.915 | 27.669 | 75.307 | 0.32 | 0.86 |
| polygon-small, intersects | 10,000 | 240.639 | 320.932 | 767.876 | 0.31 | 0.75 |
| polygon-small prepared, intersects | 10 | 1.371 | 1.099 | 1.892 | 0.72 | 1.25 |
| polygon-small prepared, intersects | 100 | 2.160 | 1.853 | 3.782 | 0.57 | 1.17 |
| polygon-small prepared, intersects | 1,000 | 4.756 | 4.710 | 12.770 | 0.37 | 1.01 |
| polygon-small prepared, intersects | 10,000 | 29.872 | 32.418 | 92.164 | 0.32 | 0.92 |
| polygon-small prepared, contains | 10 | 1.996 | 1.579 | 2.342 | 0.85 | 1.26 |
| polygon-small prepared, contains | 100 | 2.924 | 2.752 | 4.111 | 0.71 | 1.06 |
| polygon-small prepared, contains | 1,000 | 11.594 | 12.560 | 21.118 | 0.55 | 0.92 |
| polygon-small prepared, contains | 10,000 | 96.076 | 113.631 | 183.038 | 0.52 | 0.85 |
| polygon-small prepared, relate | 10 | 3.604 | 2.803 | 8.829 | 0.41 | 1.29 |
| polygon-small prepared, relate | 100 | 5.507 | 5.033 | 13.664 | 0.40 | 1.09 |
| polygon-small prepared, relate | 1,000 | 22.762 | 26.854 | 55.961 | 0.41 | 0.85 |
| polygon-small prepared, relate | 10,000 | 185.932 | 249.921 | 476.695 | 0.39 | 0.74 |
| 1 thread, intersects | 100 | 213.149 | 228.709 | 734.099 | 0.29 | 0.93 |
| 4 threads, intersects | 100 | 53.789 | 80.663 | 237.064 | 0.23 | 0.67 |
| 6 threads, intersects | 100 | 35.450 | 40.332 | 155.072 | 0.23 | 0.88 |
| 12 threads, intersects | 100 | 27.613 | 31.587 | 146.707 | 0.19 | 0.87 |
| 1 thread, relate | 100 | 752.262 | 816.405 | 2182.975 | 0.34 | 0.92 |
| 4 threads, relate | 100 | 199.287 | 232.271 | 760.350 | 0.26 | 0.86 |
| 6 threads, relate | 100 | 133.609 | 140.251 | 560.648 | 0.24 | 0.95 |
| 12 threads, relate | 100 | 107.249 | 113.989 | 494.013 | 0.22 | 0.94 |
