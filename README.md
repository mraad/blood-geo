# blood-geo

2D geometry in [Blood](https://github.com/anomalyco/blood), a new programming language: do two shapes touch, cross or contain each other?
The judge is exact arithmetic: for valid shapes `blood-geo` gives exact predicate answers, also where [GEOS](https://libgeos.org) 3.15.1 rounds and is wrong. Its library doesn't call GEOS.

<p align="center"><a href="https://claude.ai/artifact/7co4k6iGbKkXq95zqMmhhA"><img src="docs/images/explainer.png" width="720" alt="The explainer page: a park with a lake, a duck on the lake, and the matrix that says the duck is not in the park"></a></p>

**[Open the interactive explainer](https://claude.ai/artifact/7co4k6iGbKkXq95zqMmhhA)**: choose a shape and see how it relates to the park, move a ray through a
polygon, and compare the times on four processors. The same page is in this repository as [`docs/index.html`](docs/index.html).

> **This is an experiment.** Don't use it in a product. Blood is pre-alpha, and the library works with version 0.0.30.

**Contents:** [What it does](#what-it-does) · [Results](#results) · [Start](#start) · [Project layout](#project-layout) · [Run the comparisons](#run-the-comparisons) · [Limits](#limits) · [Documentation](#documentation) · [License](#license)

## What it does

```blood
let parcel = geo.Geom.from_wkb(parcel_bytes)?
let road = geo.Geom.from_wkb(road_bytes)?
if road.crosses(parcel)? { .. }
let matrix = road.relate(parcel)?                 // "101FF0212"
let is_match = road.relates_as(parcel, "T*T***T**")?
```

For WKB from a file or network, use the [ingestion policy checker](docs/guide.md#geometry-ingestion)
before a join. Strict mode rejects invalid records. Audit reports problems
without returning geometry. Quarantine lets you set bad rows aside, and
repair can return a different geometry type. See the
[worked example and expected statuses](docs/guide.md#read-the-policy-report).

| To do this | Use |
|---|---|
| Wrap all parts in their smallest convex shape | [`convex_hull`](docs/guide.md#convex-hull) |
| Get one closest pair of coordinates | [`nearest_points`](docs/guide.md#proximity) |
| Test an inclusive distance limit | [`dwithin`](docs/guide.md#proximity) |
| Measure a shape or the gap between two shapes | [`area`, `length`, `perimeter`, `centroid`, `distance`](docs/guide.md#planar-measurements) |
| Export a constructed or repaired shape | [`to_wkb`, `to_wkb_ordered`](docs/guide.md#write-wkb) |
| Read a record with a size and complexity budget | [`Geom.from_wkb_limited`](docs/guide.md#bound-a-wkb-record) |
| Ask one question about two shapes | `intersects`, `disjoint`, `equals`, `touches`, `crosses`, `within`, `contains`, `overlaps`, `covers`, `covered_by` |
| Get the full DE-9IM matrix, or compare it with a pattern | `relate`, `relates_as` |
| Ask many questions about one shape, also from many threads | `geo.Geom.prepare` |
| Find the points in a shape, without a geometry for each point | `contains_point(x, y)` on a prepared shape |
| Find the pairs of two lists that fit a question | `geo.join`, or `geo.par_join` on threads |
| Check the range of the coordinates, or the OGC rules | `fits`, `is_valid` |
| Apply strict, repair, audit or quarantine policy to WKB | [`ingest_wkb`](docs/guide.md#geometry-ingestion) |
| Find the first broken rule and its location in the geometry | [`validation_issue`](docs/guide.md#find-a-validation-problem) |
| Make a valid shape from an invalid one | `repair` |

It reads and writes 2D WKB in either byte order, including empty and invalid shapes. Predicates are exact on valid shapes. Planar measurements round to `f64`. Invalid shapes have no exact answer: `geo`
uses the method of JTS and GEOS. If the answer needs a NaN or an infinity, the call fails with `RelateError`.

[How I checked Blood’s geometry predicates against GEOS](https://thunderheadxpler.blogspot.com/2026/12/geometry-in-blood-with-geos-as-judge.html) · [Using the library to find time zones](https://thunderheadxpler.blogspot.com/2026/12/finding-time-zone-of-million-points-in.html)

## Results

<p align="center"><img src="docs/images/speed.png" width="720" alt="Dot chart of the time of Blood divided by the time of GEOS for 13 workloads and 4 sizes on an Apple M4 Max. All dots are at or left of the line of GEOS"></p>

| | Apple M4 Max | Intel Xeon E5-1620 v3, Linux | NVIDIA GB10, Linux | Intel Xeon W-2133, Windows |
|---|---:|---:|---:|---:|
| Faster than GEOS | 60 of 60 rows | 57 of 58 | 58 of 60 | 59 of 60 |
| Time compared with GEOS, median | 0.29× | 0.35× | 0.33× | 0.32× |

These are the times of version 0.1.1.

Correct answers of version 0.3.0, on the M4 Max ([results/exact.md](results/exact.md)):

| Judged with exact arithmetic | Pairs | Wrong, `geo` | Wrong, GEOS 3.15.1 |
|---|---:|---:|---:|
| Random valid pairs that almost touch, a quarter with extreme coordinates | 39,180 | 0 | 3,578 |
| Valid pairs from the test files of GEOS and JTS | 4,453 | 0 | not counted |

Time for one pair of shapes with 100 vertices on the M4 Max, one thread, in µs:

| | Blood | Zen C | GEOS | Rust `geo` |
|---|---:|---:|---:|---:|
| Do two polygons intersect? | 0.66 | 1.04 | 2.80 | 10.75 |
| The matrix of two polygons | 2.63 | 3.41 | 9.46 | 37.49 |
| Does a line cross a polygon? | 1.60 | 2.37 | 7.25 | 31.35 |
| Is a point in a polygon? | 0.071 | 0.133 | 0.344 | 0.076 |

- `geo.join` finds the zone of 20,000 points among 2,500 zones in 4.8 ms. A test of every pair takes 361 ms.
- On real map data, 5,000,000 points and 27,742 polygons, one thread takes 0.80 s on the GB10, and GEOS 1.15 to 1.43 s ([results/pip.md](results/pip.md)).
- Blood isn't always the fastest: Zen C wins about a third of the rows, most of them with 10 vertices. Zen C doesn't have the latest improvements of this library.
- Blood uses the most memory, 1.1 to 2.7 times that of Zen C and GEOS.
- [docs/known.md](docs/known.md) lists why GEOS is wrong in some pairs.

[docs/benchmarks.md](docs/benchmarks.md) has the method, all times and the limits of these numbers.

## Start

You need Blood 0.0.30 in `~/.local/blood` and Clang 16 or later. The library and the examples don't need GEOS.

```sh
git clone https://github.com/mraad/blood-geo.git
cd blood-geo
examples/run.sh                 # builds the examples and checks their output
~/.local/blood/blood test geo   # the unit tests
```

Version **0.5.10** updates the compiler to Blood 0.0.30. See the [macOS and Linux checks](results/blood-0.0.30.md).

Version **0.5.9** computes two polygon edges at a time and checks the rounding of each
centroid coordinate. See the [algorithm](docs/moments.md) and [measurements](results/zones/centroid.md).

Version **0.5.8** checks local area and centroid estimates against rounding boundaries.
Holes and multiple polygons now retry only the rings that need integer arithmetic.
See the [accuracy argument and examples](docs/moments.md) and the [benchmark results](results/zones/local.md).

Version **0.5.7** reduces the products needed for single-shell area and centroid.
See the [accuracy checks and timings](results/zones/moments.md) for the comparison with 0.5.6.

Version **0.5.6** accelerates [polygon measurements](docs/guide.md#planar-measurements) with exact fallback
and filters [convex hull](docs/guide.md#convex-hull) candidates before sorting.
See the [96-zone comparison with BloodGeo and GEOS](results/zones/README.md) for timings and exact checks.

Version **0.5.5** adds [convex hulls](docs/guide.md#convex-hull), indexed distance,
[`dwithin` and `nearest_points`](docs/guide.md#proximity). The CSV example keeps existing result permissions.
Run `bench/measures.sh 7` to compare the geometry methods with GEOS on the same inputs.
[Measurement results](results/measures.md) include both macOS and Linux ARM64.

Version **0.5.4** added [planar measurements](docs/guide.md#planar-measurements). Use `length()` for linework and
`perimeter()` to include polygon shells and holes. Run `blood test smoke` to compare measurements with GEOS.

Version **0.5.3** added [WKB budgets](docs/guide.md#bound-a-wkb-record), [validation diagnostics](docs/guide.md#find-a-validation-problem)
and [WKB output](docs/guide.md#write-wkb). Existing calls to `from_wkb` and `is_valid` still work.
If you match every case of `geo.Error`, add `LimitExceeded`.

In 0.5.2, shapes with thousands of parts became much faster if the parts come in a random order, or if both shapes have many. Many edges
that meet in one point no longer take gigabytes ([results/many-parts.md](results/many-parts.md)). The answers are those of 0.5.1.

0.5.1 works as a Git package in another project ([docs/guide.md](docs/guide.md)), and 0.4.0 and 0.5.0 didn't: they use threads in
`par_join` and `Boxes.par_of`, but didn't ask for them. A package that uses `geo` now has to grant `caps: [.Scheduler]`. The answers are those of 0.5.0.

In 0.5.0, a point in a prepared shape with thousands of parts or holes is found much faster, and so is the repair of such a shape
([results/many-parts.md](results/many-parts.md)). The [depth limit](docs/guide.md#bound-a-wkb-record) applies to both the builder and WKB. The type `Polygon`, which rounded, is gone from the library.

0.4.0 added `geo.par_join` and `geo.Boxes.par_of`, and builds the index of a long list faster. It also corrected `join` and `Boxes.near`,
which could miss neighbours of a point with NaN in y only.

Since 0.3.0 the predicates are exact, where 0.2.0 copied the wrong answers of GEOS, and `RelateError.EmptyMember` is gone. The other times in
this repository are those of 0.1.1. On the M4 Max, 0.3.0 takes 0.99 times as long as 0.2.0 in the median of 52 rows, and 1.09 times in the slowest row.
A collection of polygons that overlap can take up to twice as long (`results/exact.md`).

[docs/guide.md](docs/guide.md) shows how to use the library in your own package.

## Project layout

| Folder | Content |
|---|---|
| `geo/` | The library, in pure Blood: no host access and no C code |
| `examples/` | A short example of each part of the library, and [`pip/`](examples/pip/main.blood): the polygon of each point of a file |
| `parity/` | The exact judge, and the comparisons with GEOS |
| `bench/`, `bench.sh` | Times against Zen C, GEOS and Rust `geo`, on macOS, Linux and Windows |
| `smoke/`, `smoke.sh` | The first feasibility test. Of the Blood packages, only this one links GEOS |
| `docs/`, `results/` | The documents, and the report and times of each phase |

## Run the comparisons

They need GEOS 3.15.1, and [zenc-geo](https://github.com/mraad/zenc-geo) (with the data that its scripts make) and
[rattle-geo](https://github.com/mraad/rattle-geo) next to this folder.

| Command | What it does | Time |
|---|---|---|
| `parity/run.sh` | Reads damaged and correct WKB | 15 seconds |
| `parity/relate.sh` | Counts where the predicates differ from GEOS, which isn't always right. Also needs g++ 16 and CMake, and builds its own GEOS once | 1 minute |
| `parity/exact.sh` | Judges the predicates and `is_valid` with exact arithmetic. Run `parity/relate.sh` first | 1 minute |
| `parity/repair.sh` | Judges `repair` with GEOS. Run `parity/relate.sh` first | 15 seconds |
| `parity/linux.sh` | All of them, and more, on Linux with Docker (x86-64, or arm64 with `PLATFORM=linux/arm64`) | 2 to 4 minutes |
| `TIMES=0 ./smoke.sh` | The arithmetic, judged with exact integers where it differs from GEOS | 1 minute |
| `./bench.sh 2 3` | The times on a Mac. Also needs Zen C and Cargo | 4 minutes |

`bench/linux.sh` and `bench/windows.ps1` measure the times on Linux and Windows, without Rust.

## Limits

- 2D only. It doesn't make an intersection or a buffer.
- The speed of `is_valid` and `repair` isn't compared with GEOS.
- The test shapes are synthetic, or come from the test files of GEOS and JTS. Only point in polygon was run on real map data.
- On Windows, the exact judge wasn't run. The answers there have the same bits as on the Mac.

## Documentation

- [Guide](docs/guide.md): how to use the library, and how it works
- [Benchmarks](docs/benchmarks.md): all times on four processors
- [Known GEOS cases](docs/known.md): where GEOS is wrong or crashes, and what `geo` does
- [Notes about Blood](docs/blood-notes.md): what we learned about the language
- Reports: [smoke test](results/smoke.md), phases [1](results/phase1.md), [2](results/phase2.md), [3](results/phase3.md), [4](results/phase4.md), [5](results/phase5.md), [6](results/phase6.md), [geo 0.1.1](results/geo-0.1.1.md), [validity and repair](results/repair.md), [exact answers](results/exact.md), Blood [0.0.26](results/blood-0.0.26.md) and [0.0.28](results/blood-0.0.28.md), [point in polygon on map data](results/pip.md), and [shapes with many parts](results/many-parts.md)

Related projects: [zenc-geo](https://github.com/mraad/zenc-geo), [rattle-geo](https://github.com/mraad/rattle-geo) and [hare-geo](https://github.com/mraad/hare-geo).

## License

[MIT](LICENSE). `geo/robust.blood` and the predicates follow JTS, under [LICENSE-JTS.txt](LICENSE-JTS.txt).
