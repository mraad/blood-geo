# Benchmarks

Measured on 2026-12-28 with `geo` 0.1.1, Blood 0.0.25 and GEOS 3.15.1. All rows are in the CSV files of [`results/`](../results):
`geo-0.1.1-mac.csv`, `geo-0.1.1-xeon-e5.csv` (Intel, Linux), `geo-0.1.1-gb10.csv` (NVIDIA GB10) and `geo-0.1.1-xeon-w.csv` (Intel, Windows). The files of phase 6 have the
times before 0.1.1, and those of phase 5 the times before phase 6.

**Contents:** [Main results](#main-results) · [Machines](#machines) · [Method](#method) · [Join and points](#join-and-points) · [Threads](#threads) · [Where Blood is slower](#where-blood-is-slower) · [What 0.1.1 gained](#what-011-gained) · [What phase 6 gained](#what-phase-6-gained) · [Memory, size and build time](#memory-size-and-build-time) · [Spread](#spread) · [Limits](#limits) · [Repeat it](#repeat-it) · [All times](#all-times-in-ms)

## Main results

A ratio is the time of Blood divided by that of the other program. Below 1, Blood is faster.

| | Apple M4 Max | Intel Xeon E5-1620 v3 | NVIDIA GB10 | Intel Xeon W-2133, Windows |
|---|---:|---:|---:|---:|
| Faster than GEOS | 60 of 60 rows | 57 of 58 rows | 58 of 60 rows | 59 of 60 rows |
| Blood / GEOS, median | 0.29 | 0.35 | 0.33 | 0.32 |
| Blood / GEOS, lowest to highest | 0.14 to 0.92 | 0.08 to 1.17 | 0.15 to 1.28 | 0.11 to 1.12 |
| Faster than Zen C | 42 of 60 rows | 38 of 58 rows | 39 of 60 rows | 42 of 60 rows |
| Blood / Zen C, median | 0.77 | 0.82 | 0.73 | 0.91 |
| Blood / Zen C, lowest to highest | 0.27 to 1.72 | 0.25 to 1.44 | 0.32 to 1.53 | 0.17 to 1.30 |

- Blood, Zen C and GEOS gave the same checksum in every row, and the four machines gave the same checksums as each other.
- Zen C has the same method, but not the improvements of phase 6 and 0.1.1. They would help it too, so its ratio doesn't compare the languages alone.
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
| join of every pair | 361.31 | 1023.31 | 278.57 | 726.71 |
| join | 4.83 | 12.55 | 5.86 | 14.10 |
| build points | 0.81 | 1.68 | 0.72 | 1.97 |
| one zone | 0.45 | 1.32 | 0.42 | 1.33 |
| one zone contains_point | 0.36 | 1.20 | 0.37 | 1.10 |

- `geo.join` includes the time to make its tree. It found the same 9,043 pairs as the test of every pair.
- `contains_point` saves most where the points aren't geometries yet: then the row "build points" is saved too.

## Threads

100,000 pairs of polygons with 100 vertices. Time of Blood in ms, and how many times as fast as 1 thread:

| Threads | M4 Max, `intersects` | M4 Max, `relate` | Xeon E5, `intersects` | Xeon E5, `relate` | GB10, `intersects` | GB10, `relate` | Xeon W, `intersects` | Xeon W, `relate` |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| 1 | 70.1 (1.0×) | 275.8 (1.0×) | 205.0 (1.0×) | 752.1 (1.0×) | 75.7 (1.0×) | 311.5 (1.0×) | 213.7 (1.0×) | 748.7 (1.0×) |
| 4 | 17.4 (4.0×) | 74.4 (3.7×) | 52.0 (3.9×) | 196.3 (3.8×) | 19.5 (3.9×) | 81.6 (3.8×) | 55.3 (3.9×) | 198.6 (3.8×) |
| 6 |  |  |  |  |  |  | 40.5 (5.3×) | 133.8 (5.6×) |
| 8 | 9.3 (7.6×) | 40.5 (6.8×) | 40.9 (5.0×) | 159.9 (4.7×) | 10.0 (7.6×) | 42.6 (7.3×) |  |  |
| 10 |  |  |  |  | 9.0 (8.4×) | 35.2 (8.9×) |  |  |
| 12 | 6.6 (10.6×) | 28.0 (9.9×) |  |  |  |  | 27.4 (7.8×) | 106.3 (7.0×) |

- The Xeon E5 has 4 cores. Its 8 threads share them, so 8 threads gain little over 4.
- With 8 or more threads on the GB10, Zen C and GEOS lose time, probably because their equal shares of work also go to slow cores. Blood takes work in
  small pieces. Those ratios are about the division of work and not about geometry.

## Where Blood is slower

- **Than GEOS:** some prepared calls with 10 vertices: `contains` of `polygon-small` on the Linux machines, there also `intersects` on the GB10, and `contains` of
  `polygon-points` on Windows. They take 0.07 to 0.51 µs each.
- **Than Zen C:** about a third of the rows, more than half of them with 10 vertices. See [below](#why-zen-c-is-faster-with-10-vertices).
- **Than Rust `geo`:** four plain rows with 10 vertices, by a factor of up to 2.3.
- **Loading** takes about 3 to 25 % longer (two measurements) than before phase 6, because the direction of each ring is now found once at the start and not in each call.

### Why Zen C is faster with 10 vertices

We examined `relate` for two polygons with 10 vertices, before 0.1.1:

- On the Mac, Blood needs about 13,500 instructions for a pair and Zen C about 9,060. Both do about the same number of instructions per cycle, so the
  difference is more work and not slower memory.
- The largest differences are in finding where the edges meet and in locating a vertex in the other polygon. We don't know the cause of the second one.
- Overflow checks aren't the cause: without them Blood needs 0.3 % fewer instructions. Blood can't leave out index checks, so we didn't measure those.
- New lists are a small part at most. A test version used its memory again, with 1 allocation for a `relate` in place of 10. It was slower, because it had to
  set up and move that memory in each call. Without that cost, we estimate a gain of 5 % at most.
- `--lto full` takes 6 % less time on the GB10 for the rows with 10 vertices, but a plain point in a polygon took 20 % more. The times here are without it.

## What 0.1.1 gained

Two segments whose boxes don't meet are now left out before the call that compares them. Geometric mean of the time after divided by the time before, rows with
one thread:

| Vertices | Apple M4 Max | Intel Xeon E5-1620 v3 | NVIDIA GB10 | Intel Xeon W-2133, Windows |
|---:|---:|---:|---:|---:|
| 10 | 0.95 | 0.97 | 0.94 | 0.97 |
| 100 | 0.99 | 1.00 | 0.99 | 1.00 |
| 1,000 | 0.97 | 0.99 | 0.98 | 0.99 |
| 10,000 | 0.97 | 0.99 | 0.98 | 0.99 |
| All | 0.97 | 0.99 | 0.97 | 0.99 |

The two versions were measured at different times of the same day, so a difference of 1 or 2 % says little.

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

Measured in phase 6. Peak memory of the benchmark program with 1 pass, file included:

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
| Apple M4 Max | 13.7 % | 21.5 % | 6.1 % | 8.9 % |
| Intel Xeon E5-1620 v3 | 7.1 % | 4.4 % | 7.6 % |  |
| NVIDIA GB10 | 2.8 % | 2.2 % | 4.8 % |  |
| Intel Xeon W-2133, Windows | 13.0 % | 7.8 % | 9.4 % |  |

A first run on Windows isn't used: other work took the processor when it started, and its two rounds differed by up to 215 %. The numbers are from a second full
run on the quiet machine.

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
| polygon-polygon, intersects | 10 | 5.885 | 3.412 | 16.705 | 3.760 | 0.35 | 1.72 |
| polygon-polygon, intersects | 100 | 1.593 | 2.490 | 6.729 | 25.805 | 0.24 | 0.64 |
| polygon-polygon, intersects | 1,000 | 1.244 | 2.694 | 5.196 | 211.312 | 0.24 | 0.46 |
| polygon-polygon, intersects | 10,000 | 1.759 | 4.399 | 6.674 | 1060.173 | 0.26 | 0.40 |
| polygon-polygon, contains | 10 | 5.004 | 3.602 | 10.864 | 76.985 | 0.46 | 1.39 |
| polygon-polygon, contains | 100 | 1.046 | 1.306 | 4.836 | 90.186 | 0.22 | 0.80 |
| polygon-polygon, contains | 1,000 | 0.949 | 1.372 | 3.866 | 231.638 | 0.25 | 0.69 |
| polygon-polygon, contains | 10,000 | 1.052 | 1.608 | 3.544 | 924.160 | 0.30 | 0.65 |
| polygon-polygon, touches | 10 | 5.970 | 3.468 | 16.615 | 76.389 | 0.36 | 1.72 |
| polygon-polygon, touches | 100 | 1.564 | 2.474 | 8.144 | 90.024 | 0.19 | 0.63 |
| polygon-polygon, touches | 1,000 | 1.217 | 2.668 | 6.526 | 231.291 | 0.19 | 0.46 |
| polygon-polygon, touches | 10,000 | 1.728 | 4.399 | 8.076 | 920.869 | 0.21 | 0.39 |
| polygon-polygon, relate | 10 | 16.516 | 11.297 | 39.761 | 76.289 | 0.42 | 1.46 |
| polygon-polygon, relate | 100 | 6.311 | 8.188 | 22.697 | 89.977 | 0.28 | 0.77 |
| polygon-polygon, relate | 1,000 | 28.868 | 39.112 | 81.418 | 232.438 | 0.35 | 0.74 |
| polygon-polygon, relate | 10,000 | 279.085 | 371.233 | 822.149 | 920.971 | 0.34 | 0.75 |
| line-polygon, intersects | 10 | 2.599 | 1.911 | 6.796 | 1.409 | 0.38 | 1.36 |
| line-polygon, intersects | 100 | 0.885 | 1.359 | 3.109 | 9.584 | 0.28 | 0.65 |
| line-polygon, intersects | 1,000 | 0.630 | 1.598 | 2.562 | 56.815 | 0.25 | 0.39 |
| line-polygon, intersects | 10,000 | 0.359 | 1.293 | 1.808 | 648.824 | 0.20 | 0.28 |
| line-polygon, crosses | 10 | 10.162 | 9.767 | 22.173 | 50.255 | 0.46 | 1.04 |
| line-polygon, crosses | 100 | 3.841 | 5.681 | 17.394 | 75.230 | 0.22 | 0.68 |
| line-polygon, crosses | 1,000 | 7.863 | 13.417 | 31.840 | 169.856 | 0.25 | 0.59 |
| line-polygon, crosses | 10,000 | 33.648 | 48.772 | 99.474 | 495.337 | 0.34 | 0.69 |
| line-polygon, relate | 10 | 15.321 | 13.852 | 39.757 | 50.000 | 0.39 | 1.11 |
| line-polygon, relate | 100 | 7.403 | 10.025 | 29.540 | 75.072 | 0.25 | 0.74 |
| line-polygon, relate | 1,000 | 23.746 | 31.892 | 62.910 | 169.597 | 0.38 | 0.74 |
| line-polygon, relate | 10,000 | 186.770 | 231.567 | 436.264 | 495.730 | 0.43 | 0.81 |
| polygon-points, contains | 10 | 0.102 | 0.186 | 0.558 | 0.045 | 0.18 | 0.55 |
| polygon-points, contains | 100 | 0.283 | 0.530 | 1.374 | 0.303 | 0.21 | 0.53 |
| polygon-points, contains | 1,000 | 1.369 | 4.328 | 8.362 | 2.438 | 0.16 | 0.32 |
| polygon-points, contains | 10,000 | 11.679 | 42.758 | 80.934 | 26.611 | 0.14 | 0.27 |
| polygon-points prepared, contains | 10 | 0.092 | 0.093 | 0.126 | 1.352 | 0.73 | 0.99 |
| polygon-points prepared, contains | 100 | 0.149 | 0.174 | 0.271 | 2.325 | 0.55 | 0.86 |
| polygon-points prepared, contains | 1,000 | 0.667 | 0.861 | 1.875 | 7.056 | 0.36 | 0.77 |
| polygon-points prepared, contains | 10,000 | 6.008 | 8.929 | 24.533 | 108.912 | 0.24 | 0.67 |
| polygon-small, intersects | 10 | 0.638 | 0.385 | 1.667 | 0.337 | 0.38 | 1.66 |
| polygon-small, intersects | 100 | 1.336 | 1.711 | 5.658 | 4.428 | 0.24 | 0.78 |
| polygon-small, intersects | 1,000 | 7.136 | 15.507 | 38.136 | 40.080 | 0.19 | 0.46 |
| polygon-small, intersects | 10,000 | 82.334 | 173.972 | 340.415 | 381.097 | 0.24 | 0.47 |
| polygon-small prepared, intersects | 10 | 0.502 | 0.360 | 0.633 | 5.452 | 0.79 | 1.40 |
| polygon-small prepared, intersects | 100 | 0.804 | 0.583 | 1.277 | 8.950 | 0.63 | 1.38 |
| polygon-small prepared, intersects | 1,000 | 1.715 | 1.552 | 5.064 | 24.300 | 0.34 | 1.10 |
| polygon-small prepared, intersects | 10,000 | 8.922 | 10.229 | 40.592 | 205.981 | 0.22 | 0.87 |
| polygon-small prepared, contains | 10 | 0.698 | 0.509 | 0.757 | 5.431 | 0.92 | 1.37 |
| polygon-small prepared, contains | 100 | 1.084 | 0.857 | 1.411 | 8.888 | 0.77 | 1.26 |
| polygon-small prepared, contains | 1,000 | 4.673 | 4.238 | 8.147 | 24.154 | 0.57 | 1.10 |
| polygon-small prepared, contains | 10,000 | 37.838 | 37.730 | 74.259 | 206.345 | 0.51 | 1.00 |
| polygon-small prepared, relate | 10 | 1.296 | 0.856 | 2.591 | 5.399 | 0.50 | 1.51 |
| polygon-small prepared, relate | 100 | 2.056 | 1.575 | 4.201 | 8.874 | 0.49 | 1.31 |
| polygon-small prepared, relate | 1,000 | 9.606 | 9.386 | 20.296 | 24.143 | 0.47 | 1.02 |
| polygon-small prepared, relate | 10,000 | 77.910 | 85.460 | 174.861 | 206.756 | 0.45 | 0.91 |
| 1 thread, intersects | 100 | 70.098 | 108.706 | 285.486 | 1076.077 | 0.25 | 0.64 |
| 4 threads, intersects | 100 | 17.416 | 28.084 | 99.091 | 276.062 | 0.18 | 0.62 |
| 8 threads, intersects | 100 | 9.265 | 14.005 | 53.706 | 145.850 | 0.17 | 0.66 |
| 12 threads, intersects | 100 | 6.596 | 14.428 | 45.445 | 114.303 | 0.15 | 0.46 |
| 1 thread, relate | 100 | 275.795 | 351.034 | 825.993 | 3805.706 | 0.33 | 0.79 |
| 4 threads, relate | 100 | 74.434 | 90.300 | 256.069 | 1189.042 | 0.29 | 0.82 |
| 8 threads, relate | 100 | 40.452 | 45.342 | 136.478 | 602.464 | 0.30 | 0.89 |
| 12 threads, relate | 100 | 27.959 | 35.499 | 107.277 | 460.825 | 0.26 | 0.79 |

### Intel Xeon E5-1620 v3

| Workload | Vertices | Blood | Zen C | GEOS | Blood / GEOS | Blood / Zen C |
|---|---:|---:|---:|---:|---:|---:|
| polygon-polygon, intersects | 10 | 17.265 | 12.267 | 36.754 | 0.47 | 1.41 |
| polygon-polygon, intersects | 100 | 4.782 | 6.846 | 16.021 | 0.30 | 0.70 |
| polygon-polygon, intersects | 1,000 | 3.388 | 5.539 | 12.243 | 0.28 | 0.61 |
| polygon-polygon, intersects | 10,000 | 4.090 | 7.530 | 16.316 | 0.25 | 0.54 |
| polygon-polygon, contains | 10 | 16.862 | 14.671 | 26.012 | 0.65 | 1.15 |
| polygon-polygon, contains | 100 | 2.570 | 3.399 | 8.905 | 0.29 | 0.76 |
| polygon-polygon, contains | 1,000 | 2.294 | 3.138 | 7.584 | 0.30 | 0.73 |
| polygon-polygon, contains | 10,000 | 2.490 | 3.026 | 8.796 | 0.28 | 0.82 |
| polygon-polygon, touches | 10 | 18.186 | 12.667 | 38.139 | 0.48 | 1.44 |
| polygon-polygon, touches | 100 | 4.891 | 6.879 | 16.295 | 0.30 | 0.71 |
| polygon-polygon, touches | 1,000 | 3.398 | 5.536 | 10.908 | 0.31 | 0.61 |
| polygon-polygon, touches | 10,000 | 4.126 | 7.540 | 16.236 | 0.25 | 0.55 |
| polygon-polygon, relate | 10 | 46.965 | 39.919 | 93.771 | 0.50 | 1.18 |
| polygon-polygon, relate | 100 | 17.948 | 23.386 | 54.532 | 0.33 | 0.77 |
| polygon-polygon, relate | 1,000 | 70.976 | 102.840 | 232.177 | 0.31 | 0.69 |
| polygon-polygon, relate | 10,000 | 884.310 | 1034.725 | 2860.999 | 0.31 | 0.85 |
| line-polygon, intersects | 10 | 9.348 | 7.128 | 16.581 | 0.56 | 1.31 |
| line-polygon, intersects | 100 | 2.472 | 3.233 | 7.053 | 0.35 | 0.76 |
| line-polygon, intersects | 1,000 | 1.804 | 3.060 | 5.413 | 0.33 | 0.59 |
| line-polygon, intersects | 10,000 | 1.035 | 2.302 | 3.860 | 0.27 | 0.45 |
| line-polygon, crosses | 10 | 32.048 | 28.407 | 51.524 | 0.62 | 1.13 |
| line-polygon, crosses | 100 | 11.095 | 13.901 | 36.085 | 0.31 | 0.80 |
| line-polygon, crosses | 1,000 | 20.464 | 30.140 | 58.188 | 0.35 | 0.68 |
| line-polygon, crosses | 10,000 | 90.974 | 127.999 | 224.179 | 0.41 | 0.71 |
| line-polygon, relate | 10 | 47.510 | 39.584 | 80.108 | 0.59 | 1.20 |
| line-polygon, relate | 100 | 21.200 | 24.979 | 54.125 | 0.39 | 0.85 |
| line-polygon, relate | 1,000 | 61.875 | 74.842 | 138.800 | 0.45 | 0.83 |
| line-polygon, relate | 10,000 | 563.407 | 618.744 | 1310.760 | 0.43 | 0.91 |
| polygon-points, contains | 10 | 0.241 | 0.414 | 1.607 | 0.15 | 0.58 |
| polygon-points, contains | 100 | 0.518 | 1.113 | 3.781 | 0.14 | 0.47 |
| polygon-points, contains | 1,000 | 1.994 | 7.344 | 22.466 | 0.09 | 0.27 |
| polygon-points, contains | 10,000 | 16.183 | 65.586 | 208.441 | 0.08 | 0.25 |
| polygon-points prepared, contains | 10 | 0.266 | 0.238 | 0.267 | 1.00 | 1.12 |
| polygon-points prepared, contains | 100 | 0.476 | 0.425 | 0.638 | 0.75 | 1.12 |
| polygon-points prepared, contains | 1,000 | 2.295 | 2.038 | 4.165 | 0.55 | 1.13 |
| polygon-points prepared, contains | 10,000 | 19.761 | 18.263 | 40.672 | 0.49 | 1.08 |
| polygon-small, intersects | 10 | 1.598 | 1.312 | 3.768 | 0.42 | 1.22 |
| polygon-small, intersects | 100 | 3.636 | 3.993 | 11.530 | 0.32 | 0.91 |
| polygon-small, intersects | 1,000 | 20.194 | 34.984 | 74.844 | 0.27 | 0.58 |
| polygon-small, intersects | 10,000 | 236.859 | 373.083 | 688.019 | 0.34 | 0.63 |
| polygon-small prepared, intersects | 10 | 1.412 | 1.200 | 1.459 | 0.97 | 1.18 |
| polygon-small prepared, intersects | 100 | 2.405 | 1.903 | 3.142 | 0.77 | 1.26 |
| polygon-small prepared, intersects | 1,000 | 5.051 | 4.438 | 10.637 | 0.47 | 1.14 |
| polygon-small prepared, intersects | 10,000 | 26.758 | 22.138 | 79.942 | 0.33 | 1.21 |
| polygon-small prepared, contains | 10 | 2.042 | 1.771 | 1.745 | 1.17 | 1.15 |
| polygon-small prepared, contains | 100 | 3.239 | 2.707 | 3.438 | 0.94 | 1.20 |
| polygon-small prepared, contains | 1,000 | 12.504 | 12.710 | 18.201 | 0.69 | 0.98 |
| polygon-small prepared, contains | 10,000 | 97.547 | 104.583 | 158.470 | 0.62 | 0.93 |
| polygon-small prepared, relate | 10 | 3.751 | 3.203 | 6.652 | 0.56 | 1.17 |
| polygon-small prepared, relate | 100 | 6.164 | 5.329 | 11.294 | 0.55 | 1.16 |
| polygon-small prepared, relate | 1,000 | 24.772 | 27.881 | 53.857 | 0.46 | 0.89 |
| polygon-small prepared, relate | 10,000 | 197.003 | 240.566 | 463.410 | 0.43 | 0.82 |
| 1 thread, intersects | 100 | 205.012 | 288.925 | 679.079 | 0.30 | 0.71 |
| 4 threads, intersects | 100 | 52.018 | 73.719 | 172.757 | 0.30 | 0.71 |
| 8 threads, intersects | 100 | 40.893 | 52.262 | 138.291 | 0.30 | 0.78 |
| 1 thread, relate | 100 | 752.061 | 969.985 | 2275.958 | 0.33 | 0.78 |
| 4 threads, relate | 100 | 196.300 | 244.842 | 575.243 | 0.34 | 0.80 |
| 8 threads, relate | 100 | 159.937 | 181.488 | 482.658 | 0.33 | 0.88 |

### NVIDIA GB10

| Workload | Vertices | Blood | Zen C | GEOS | Blood / GEOS | Blood / Zen C |
|---|---:|---:|---:|---:|---:|---:|
| polygon-polygon, intersects | 10 | 5.364 | 4.126 | 13.497 | 0.40 | 1.30 |
| polygon-polygon, intersects | 100 | 1.893 | 3.282 | 7.009 | 0.27 | 0.58 |
| polygon-polygon, intersects | 1,000 | 1.455 | 3.020 | 5.699 | 0.26 | 0.48 |
| polygon-polygon, intersects | 10,000 | 1.711 | 4.130 | 8.269 | 0.21 | 0.41 |
| polygon-polygon, contains | 10 | 5.028 | 4.000 | 9.116 | 0.55 | 1.26 |
| polygon-polygon, contains | 100 | 1.067 | 1.759 | 3.767 | 0.28 | 0.61 |
| polygon-polygon, contains | 1,000 | 0.971 | 1.654 | 3.552 | 0.27 | 0.59 |
| polygon-polygon, contains | 10,000 | 1.023 | 1.641 | 4.192 | 0.24 | 0.62 |
| polygon-polygon, touches | 10 | 5.804 | 4.433 | 14.748 | 0.39 | 1.31 |
| polygon-polygon, touches | 100 | 1.871 | 3.258 | 7.080 | 0.26 | 0.57 |
| polygon-polygon, touches | 1,000 | 1.435 | 2.989 | 5.770 | 0.25 | 0.48 |
| polygon-polygon, touches | 10,000 | 1.690 | 4.118 | 7.688 | 0.22 | 0.41 |
| polygon-polygon, relate | 10 | 17.447 | 13.400 | 36.950 | 0.47 | 1.30 |
| polygon-polygon, relate | 100 | 7.533 | 10.581 | 23.270 | 0.32 | 0.71 |
| polygon-polygon, relate | 1,000 | 33.219 | 39.832 | 100.700 | 0.33 | 0.83 |
| polygon-polygon, relate | 10,000 | 381.864 | 418.589 | 1291.968 | 0.30 | 0.91 |
| line-polygon, intersects | 10 | 2.576 | 2.223 | 6.079 | 0.42 | 1.16 |
| line-polygon, intersects | 100 | 1.026 | 1.519 | 3.067 | 0.33 | 0.68 |
| line-polygon, intersects | 1,000 | 0.696 | 1.605 | 2.451 | 0.28 | 0.43 |
| line-polygon, intersects | 10,000 | 0.402 | 1.249 | 1.779 | 0.23 | 0.32 |
| line-polygon, crosses | 10 | 10.623 | 10.892 | 20.743 | 0.51 | 0.98 |
| line-polygon, crosses | 100 | 4.465 | 6.942 | 16.244 | 0.27 | 0.64 |
| line-polygon, crosses | 1,000 | 8.945 | 15.702 | 27.184 | 0.33 | 0.57 |
| line-polygon, crosses | 10,000 | 38.821 | 55.389 | 96.291 | 0.40 | 0.70 |
| line-polygon, relate | 10 | 16.213 | 15.257 | 32.680 | 0.50 | 1.06 |
| line-polygon, relate | 100 | 8.457 | 12.087 | 24.177 | 0.35 | 0.70 |
| line-polygon, relate | 1,000 | 26.481 | 34.306 | 61.792 | 0.43 | 0.77 |
| line-polygon, relate | 10,000 | 220.391 | 238.975 | 538.881 | 0.41 | 0.92 |
| polygon-points, contains | 10 | 0.103 | 0.159 | 0.678 | 0.15 | 0.64 |
| polygon-points, contains | 100 | 0.300 | 0.500 | 1.417 | 0.21 | 0.60 |
| polygon-points, contains | 1,000 | 1.461 | 3.928 | 7.477 | 0.20 | 0.37 |
| polygon-points, contains | 10,000 | 12.756 | 38.111 | 75.204 | 0.17 | 0.33 |
| polygon-points prepared, contains | 10 | 0.110 | 0.094 | 0.112 | 0.98 | 1.16 |
| polygon-points prepared, contains | 100 | 0.206 | 0.166 | 0.269 | 0.76 | 1.24 |
| polygon-points prepared, contains | 1,000 | 0.834 | 0.970 | 2.049 | 0.41 | 0.86 |
| polygon-points prepared, contains | 10,000 | 6.909 | 8.090 | 23.251 | 0.30 | 0.85 |
| polygon-small, intersects | 10 | 0.609 | 0.397 | 1.390 | 0.44 | 1.53 |
| polygon-small, intersects | 100 | 1.434 | 1.610 | 4.311 | 0.33 | 0.89 |
| polygon-small, intersects | 1,000 | 8.188 | 13.797 | 23.225 | 0.35 | 0.59 |
| polygon-small, intersects | 10,000 | 71.597 | 137.343 | 203.620 | 0.35 | 0.52 |
| polygon-small prepared, intersects | 10 | 0.550 | 0.399 | 0.534 | 1.03 | 1.38 |
| polygon-small prepared, intersects | 100 | 0.929 | 0.710 | 1.254 | 0.74 | 1.31 |
| polygon-small prepared, intersects | 1,000 | 1.982 | 1.888 | 4.785 | 0.41 | 1.05 |
| polygon-small prepared, intersects | 10,000 | 9.901 | 9.699 | 39.941 | 0.25 | 1.02 |
| polygon-small prepared, contains | 10 | 0.797 | 0.560 | 0.624 | 1.28 | 1.42 |
| polygon-small prepared, contains | 100 | 1.294 | 1.049 | 1.343 | 0.96 | 1.23 |
| polygon-small prepared, contains | 1,000 | 5.605 | 5.242 | 7.945 | 0.71 | 1.07 |
| polygon-small prepared, contains | 10,000 | 44.059 | 40.357 | 73.462 | 0.60 | 1.09 |
| polygon-small prepared, relate | 10 | 1.416 | 0.980 | 2.618 | 0.54 | 1.44 |
| polygon-small prepared, relate | 100 | 2.444 | 2.001 | 4.686 | 0.52 | 1.22 |
| polygon-small prepared, relate | 1,000 | 11.221 | 10.742 | 23.874 | 0.47 | 1.04 |
| polygon-small prepared, relate | 10,000 | 90.609 | 87.849 | 210.730 | 0.43 | 1.03 |
| 1 thread, intersects | 100 | 75.683 | 133.669 | 293.391 | 0.26 | 0.57 |
| 4 threads, intersects | 100 | 19.490 | 34.203 | 75.756 | 0.26 | 0.57 |
| 8 threads, intersects | 100 | 10.012 | 17.231 | 49.872 | 0.20 | 0.58 |
| 10 threads, intersects | 100 | 9.022 | 22.659 | 44.175 | 0.20 | 0.40 |
| 1 thread, relate | 100 | 311.478 | 432.766 | 951.304 | 0.33 | 0.72 |
| 4 threads, relate | 100 | 81.638 | 109.156 | 250.865 | 0.33 | 0.75 |
| 8 threads, relate | 100 | 42.638 | 69.082 | 141.098 | 0.30 | 0.62 |
| 10 threads, relate | 100 | 35.190 | 60.450 | 119.298 | 0.29 | 0.58 |

### Intel Xeon W-2133, Windows

| Workload | Vertices | Blood | Zen C | GEOS | Blood / GEOS | Blood / Zen C |
|---|---:|---:|---:|---:|---:|---:|
| polygon-polygon, intersects | 10 | 19.238 | 15.141 | 61.605 | 0.31 | 1.27 |
| polygon-polygon, intersects | 100 | 5.328 | 5.481 | 17.938 | 0.30 | 0.97 |
| polygon-polygon, intersects | 1,000 | 3.494 | 4.772 | 11.411 | 0.31 | 0.73 |
| polygon-polygon, intersects | 10,000 | 4.122 | 7.029 | 22.432 | 0.18 | 0.59 |
| polygon-polygon, contains | 10 | 17.027 | 15.087 | 40.796 | 0.42 | 1.13 |
| polygon-polygon, contains | 100 | 2.776 | 2.585 | 10.200 | 0.27 | 1.07 |
| polygon-polygon, contains | 1,000 | 2.391 | 2.413 | 5.888 | 0.41 | 0.99 |
| polygon-polygon, contains | 10,000 | 2.512 | 2.579 | 11.636 | 0.22 | 0.97 |
| polygon-polygon, touches | 10 | 21.694 | 17.371 | 62.722 | 0.35 | 1.25 |
| polygon-polygon, touches | 100 | 5.313 | 5.498 | 17.572 | 0.30 | 0.97 |
| polygon-polygon, touches | 1,000 | 3.400 | 4.780 | 10.902 | 0.31 | 0.71 |
| polygon-polygon, touches | 10,000 | 4.121 | 7.072 | 23.277 | 0.18 | 0.58 |
| polygon-polygon, relate | 10 | 48.999 | 41.426 | 130.931 | 0.37 | 1.18 |
| polygon-polygon, relate | 100 | 17.898 | 19.872 | 51.541 | 0.35 | 0.90 |
| polygon-polygon, relate | 1,000 | 72.092 | 111.317 | 223.828 | 0.32 | 0.65 |
| polygon-polygon, relate | 10,000 | 891.727 | 1225.671 | 2946.900 | 0.30 | 0.73 |
| line-polygon, intersects | 10 | 10.346 | 9.615 | 28.842 | 0.36 | 1.08 |
| line-polygon, intersects | 100 | 2.654 | 3.168 | 8.531 | 0.31 | 0.84 |
| line-polygon, intersects | 1,000 | 1.706 | 3.105 | 5.435 | 0.31 | 0.55 |
| line-polygon, intersects | 10,000 | 2.566 | 2.431 | 4.181 | 0.61 | 1.06 |
| line-polygon, crosses | 10 | 31.898 | 30.231 | 77.558 | 0.41 | 1.06 |
| line-polygon, crosses | 100 | 11.730 | 12.579 | 43.945 | 0.27 | 0.93 |
| line-polygon, crosses | 1,000 | 21.208 | 28.408 | 71.186 | 0.30 | 0.75 |
| line-polygon, crosses | 10,000 | 98.223 | 136.777 | 262.419 | 0.37 | 0.72 |
| line-polygon, relate | 10 | 49.589 | 42.914 | 117.111 | 0.42 | 1.16 |
| line-polygon, relate | 100 | 22.367 | 22.740 | 63.249 | 0.35 | 0.98 |
| line-polygon, relate | 1,000 | 62.513 | 73.831 | 158.079 | 0.40 | 0.85 |
| line-polygon, relate | 10,000 | 591.501 | 680.999 | 1401.319 | 0.42 | 0.87 |
| polygon-points, contains | 10 | 0.267 | 0.518 | 2.186 | 0.12 | 0.51 |
| polygon-points, contains | 100 | 0.496 | 1.299 | 3.958 | 0.13 | 0.38 |
| polygon-points, contains | 1,000 | 1.757 | 8.665 | 15.474 | 0.11 | 0.20 |
| polygon-points, contains | 10,000 | 13.888 | 84.155 | 129.000 | 0.11 | 0.17 |
| polygon-points prepared, contains | 10 | 0.282 | 0.336 | 0.251 | 1.12 | 0.84 |
| polygon-points prepared, contains | 100 | 0.476 | 0.593 | 0.668 | 0.71 | 0.80 |
| polygon-points prepared, contains | 1,000 | 2.235 | 2.768 | 4.751 | 0.47 | 0.81 |
| polygon-points prepared, contains | 10,000 | 23.726 | 26.890 | 45.525 | 0.52 | 0.88 |
| polygon-small, intersects | 10 | 1.502 | 1.156 | 6.079 | 0.25 | 1.30 |
| polygon-small, intersects | 100 | 3.678 | 3.631 | 15.683 | 0.23 | 1.01 |
| polygon-small, intersects | 1,000 | 23.977 | 27.672 | 75.456 | 0.32 | 0.87 |
| polygon-small, intersects | 10,000 | 240.422 | 320.838 | 767.115 | 0.31 | 0.75 |
| polygon-small prepared, intersects | 10 | 1.281 | 1.096 | 1.855 | 0.69 | 1.17 |
| polygon-small prepared, intersects | 100 | 2.147 | 1.856 | 3.758 | 0.57 | 1.16 |
| polygon-small prepared, intersects | 1,000 | 4.697 | 4.720 | 12.660 | 0.37 | 1.00 |
| polygon-small prepared, intersects | 10,000 | 29.649 | 30.147 | 92.082 | 0.32 | 0.98 |
| polygon-small prepared, contains | 10 | 1.834 | 1.570 | 2.292 | 0.80 | 1.17 |
| polygon-small prepared, contains | 100 | 2.885 | 2.753 | 4.110 | 0.70 | 1.05 |
| polygon-small prepared, contains | 1,000 | 11.306 | 12.578 | 21.022 | 0.54 | 0.90 |
| polygon-small prepared, contains | 10,000 | 92.255 | 111.115 | 180.900 | 0.51 | 0.83 |
| polygon-small prepared, relate | 10 | 3.353 | 2.794 | 8.712 | 0.38 | 1.20 |
| polygon-small prepared, relate | 100 | 5.446 | 5.050 | 13.612 | 0.40 | 1.08 |
| polygon-small prepared, relate | 1,000 | 22.188 | 26.896 | 56.050 | 0.40 | 0.82 |
| polygon-small prepared, relate | 10,000 | 178.185 | 248.042 | 480.421 | 0.37 | 0.72 |
| 1 thread, intersects | 100 | 213.749 | 231.423 | 733.610 | 0.29 | 0.92 |
| 4 threads, intersects | 100 | 55.328 | 81.434 | 232.661 | 0.24 | 0.68 |
| 6 threads, intersects | 100 | 40.505 | 39.779 | 158.851 | 0.25 | 1.02 |
| 12 threads, intersects | 100 | 27.434 | 31.849 | 140.534 | 0.20 | 0.86 |
| 1 thread, relate | 100 | 748.660 | 817.685 | 2158.591 | 0.35 | 0.92 |
| 4 threads, relate | 100 | 198.622 | 232.360 | 748.797 | 0.27 | 0.85 |
| 6 threads, relate | 100 | 133.795 | 140.694 | 537.377 | 0.25 | 0.95 |
| 12 threads, relate | 100 | 106.314 | 114.865 | 497.062 | 0.21 | 0.93 |
