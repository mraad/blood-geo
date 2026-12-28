# blood-geo

2D geometry in [Blood](https://github.com/anomalyco/blood), with [GEOS](https://libgeos.org) 3.15.1 as the judge. It follows
zenc-geo, rattle-geo and hare-geo.

> **This is an experiment**, and only its feasibility test is done: see [the results](results/smoke.md).

| Folder | Content |
|---|---|
| `geo/` | The library, in pure Blood: robust arithmetic, and polygons with one ring |
| `smoke/` | The test program. Only this package links GEOS |
| `smoke.sh` | All checks, in about 75 seconds. `TIMES=0 ./smoke.sh` leaves out the timing |

You need Blood 0.0.25 in `~/.local/blood`, GEOS 3.15.1, and `zenc-geo` (with its data and `bench-zenc`) and `rattle-geo` next to this folder.
[docs/blood-notes.md](docs/blood-notes.md) has what we learned about the language.

MIT license. `geo/robust.blood` follows JTS, under [LICENSE-JTS.txt](LICENSE-JTS.txt).
