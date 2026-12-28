# blood-geo

2D geometry in [Blood](https://github.com/anomalyco/blood), with [GEOS](https://libgeos.org) 3.15.1 as the judge. It follows
zenc-geo, rattle-geo and hare-geo.

> **This is an experiment**, and so far it has only geometries and robust arithmetic, no predicates. Results: [the smoke test](results/smoke.md)
> and [phase 1](results/phase1.md).

| Folder | Content |
|---|---|
| `geo/` | The library, in pure Blood: robust arithmetic, all 2D types with a WKB reader (`Geom`), and a faster `Polygon` with one ring |
| `parity/` | The comparison of `Geom` with GEOS: `parity/run.sh`, in about 15 seconds |
| `smoke/` | The program of the smoke test. Of the Blood packages, only this one links GEOS |
| `smoke.sh` | All checks, in about 75 seconds. `TIMES=0 ./smoke.sh` leaves out the timing |

You need Blood 0.0.25 in `~/.local/blood`, GEOS 3.15.1, and `zenc-geo` (with its data and `bench-zenc`) and `rattle-geo` next to this folder.
[docs/blood-notes.md](docs/blood-notes.md) has what we learned about the language.

MIT license. `geo/robust.blood` follows JTS, under [LICENSE-JTS.txt](LICENSE-JTS.txt).
