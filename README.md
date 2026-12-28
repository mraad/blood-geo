# blood-geo

2D geometry in [Blood](https://github.com/anomalyco/blood), with [GEOS](https://libgeos.org) 3.15.1 as the judge. It follows
zenc-geo, rattle-geo and hare-geo.

> **This is an experiment.** It has the OGC predicates and the DE-9IM matrix, with the same answers as GEOS in all tests so far. It has
> not been tuned for speed. It ran on one Mac, and there also on emulated x86-64 Linux. Results: [smoke test](results/smoke.md),
> [phase 1](results/phase1.md), [phase 2](results/phase2.md), [phase 3](results/phase3.md).

```blood
let parcel = geo.Geom.from_wkb(parcel_bytes)?
let road = geo.Geom.from_wkb(road_bytes)?
if road.crosses(parcel)? { .. }
let matrix = road.relate(parcel)?                 // "101FF0212"
let is_match = road.relates_as(parcel, "T*T***T**")?
```

The predicates are `intersects`, `disjoint`, `equals`, `touches`, `crosses`, `within`, `contains`, `overlaps`, `covers` and `covered_by`.
Where GEOS gives a wrong answer, `geo` gives the same one. Where GEOS throws or crashes, the call fails with `RelateError`.

| Folder | Content |
|---|---|
| `geo/` | The library, in pure Blood: all 2D types with a WKB reader and the predicates (`Geom`), robust arithmetic, and a faster `Polygon` with one ring |
| `parity/` | The comparisons with GEOS: `parity/run.sh` for WKB, in about 15 seconds, and `parity/relate.sh` for the predicates, in about a minute. `parity/linux.sh` runs both, and more, on x86-64 Linux with Docker |
| `smoke/` | The program of the smoke test. Of the Blood packages, only this one links GEOS |
| `smoke.sh` | All checks, in about 75 seconds. `TIMES=0 ./smoke.sh` leaves out the timing |

You need Blood 0.0.25 in `~/.local/blood`, GEOS 3.15.1, and `zenc-geo` (with its data and `bench-zenc`) and `rattle-geo` next to this folder.
[docs/known.md](docs/known.md) has the decisions about GEOS's own faults, and [docs/blood-notes.md](docs/blood-notes.md) has what we learned about the language.

`parity/relate.sh` also needs g++ 16 and CMake, and builds its own GEOS once, in about a minute.

MIT license. `geo/robust.blood` and the predicates follow JTS, under [LICENSE-JTS.txt](LICENSE-JTS.txt).
