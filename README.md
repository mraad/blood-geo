# blood-geo

2D geometry in [Blood](https://github.com/anomalyco/blood), with [GEOS](https://libgeos.org) 3.15.1 as the judge. It follows
zenc-geo, rattle-geo and hare-geo.

> **This is an experiment.** It has the OGC predicates and the DE-9IM matrix, with the same answers as GEOS in all tests so far. In
> its benchmarks the median time is 0.29 to 0.35 of that of GEOS, and it is faster in 233 of 238 rows. It ran on a Mac, an Intel and an ARM Linux machine, and Windows. Results:
> [smoke test](results/smoke.md), [phase 1](results/phase1.md), [phase 2](results/phase2.md), [phase 3](results/phase3.md),
> [phase 4](results/phase4.md), [phase 5](results/phase5.md),
> [phase 6](results/phase6.md).

```blood
let parcel = geo.Geom.from_wkb(parcel_bytes)?
let road = geo.Geom.from_wkb(road_bytes)?
if road.crosses(parcel)? { .. }
let matrix = road.relate(parcel)?                 // "101FF0212"
let is_match = road.relates_as(parcel, "T*T***T**")?
```

For many questions about one geometry, prepare it. The answers are the same. It never changes, so threads can share it:

```blood
let zone = geo.Geom.prepare(move parcel)
let hits = std.tasks.par_map_dynamic(roads, 64) { road => try zone.intersects(road) }
```

[docs/guide.md](docs/guide.md) shows how to use the library and how it works. [docs/benchmarks.md](docs/benchmarks.md) has all times, on three
processors, with memory and program size. `docs/index.html` is an explainer for a browser.

`geo.join` finds the pairs of two lists that fit a question, without a test of every pair, and `zone.contains_point(x, y)` needs no geometry for the point.

The predicates are `intersects`, `disjoint`, `equals`, `touches`, `crosses`, `within`, `contains`, `overlaps`, `covers` and `covered_by`.
Where GEOS gives a wrong answer, `geo` gives the same one. Where GEOS throws or crashes, the call fails with `RelateError`.

| Folder | Content |
|---|---|
| `geo/` | The library, in pure Blood: all 2D types with a WKB reader and the predicates (`Geom`), robust arithmetic, and a faster `Polygon` with one ring |
| `parity/` | The comparisons with GEOS: `parity/run.sh` for WKB, in about 15 seconds, and `parity/relate.sh` for the predicates, in about a minute. `parity/linux.sh` runs both, and more, on Linux with Docker (x86-64, or arm64 with `PLATFORM=linux/arm64`) |
| `examples/` | A short example of each part of the library. `examples/run.sh` builds and checks them |
| `smoke/` | The program of the smoke test. Of the Blood packages, only this one links GEOS |
| `bench/`, `bench.sh` | Times of the predicates against Zen C, GEOS and Rust `geo`, in about 2 minutes. Also needs Zen C and Cargo. `bench/linux.sh` and `bench/windows.ps1` do the same on Linux and Windows, without Rust |
| `smoke.sh` | All checks, in about 75 seconds. `TIMES=0 ./smoke.sh` leaves out the timing |

You need Blood 0.0.25 in `~/.local/blood`, GEOS 3.15.1, and `zenc-geo` (with its data and `bench-zenc`) and `rattle-geo` next to this folder.
[docs/known.md](docs/known.md) has the decisions about GEOS's own faults, and [docs/blood-notes.md](docs/blood-notes.md) has what we learned about the language.

`parity/relate.sh` also needs g++ 16 and CMake, and builds its own GEOS once, in about a minute.

MIT license. `geo/robust.blood` and the predicates follow JTS, under [LICENSE-JTS.txt](LICENSE-JTS.txt).
