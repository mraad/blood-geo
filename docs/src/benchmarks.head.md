# Benchmarks

Measured on 2026-12-28 with `geo` 0.1.1, Blood 0.0.25 and GEOS 3.15.1. All rows are in the CSV files of [`results/`](../results):
`geo-0.1.1-mac.csv`, `geo-0.1.1-xeon-e5.csv` (Intel, Linux), `geo-0.1.1-gb10.csv` (NVIDIA GB10) and `geo-0.1.1-xeon-w.csv` (Intel, Windows). The files of phase 6 have the
times before 0.1.1, and those of phase 5 the times before phase 6.

**Contents:** [Main results](#main-results) · [Machines](#machines) · [Method](#method) · [Join and points](#join-and-points) · [Threads](#threads) · [Where Blood is slower](#where-blood-is-slower) · [What 0.1.1 gained](#what-011-gained) · [What phase 6 gained](#what-phase-6-gained) · [Memory, size and build time](#memory-size-and-build-time) · [Spread](#spread) · [Limits](#limits) · [Repeat it](#repeat-it) · [All times](#all-times-in-ms)

## Main results

A ratio is the time of Blood divided by that of the other program. Below 1, Blood is faster.

@@MAIN@@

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
@@JOIN@@

- `geo.join` includes the time to make its tree. It found the same 9,043 pairs as the test of every pair.
- `contains_point` saves most where the points aren't geometries yet: then the row "build points" is saved too.

## Threads

100,000 pairs of polygons with 100 vertices. Time of Blood in ms, and how many times as fast as 1 thread:

| Threads | M4 Max, `intersects` | M4 Max, `relate` | Xeon E5, `intersects` | Xeon E5, `relate` | GB10, `intersects` | GB10, `relate` | Xeon W, `intersects` | Xeon W, `relate` |
|---:|---:|---:|---:|---:|---:|---:|---:|---:|
@@THREADS@@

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

@@GAIN011@@

The two versions were measured at different times of the same day, so a difference of 1 or 2 % says little.

## What phase 6 gained

Geometric mean of the time after divided by the time before, rows with one thread. Windows has no times from before:

@@GAIN@@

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

@@SPREAD@@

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

@@TABLES@@
