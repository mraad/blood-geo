# Real time zones, geo 0.5.6

The [raw CSV](timings.csv) gives median and minimum milliseconds per **whole batch** on one CPU thread.
Each measurement has two warmups and 15 timed passes. Geometry construction, file reads and result
checks happen outside the timer. Hull calls include output construction. Both comparison builds use
Blood 0.0.28 and GEOS 3.15.1. BloodGeo 0.1.13 (`b84ff54`) normally pins 0.0.27. The temporary workspace
uses its two production packages without their test dependencies. Neither production library links GEOS.

## Median milliseconds per batch

| CPU | Operation | geo 0.5.5 | geo 0.5.6 | Speedup | BloodGeo | GEOS |
|---|---|---:|---:|---:|---:|---:|
| M4 Max | area | 7.817 | 0.555 | 14.10× | 0.103 | 0.047 |
| M4 Max | centroid | 13.967 | 8.565 | 1.63× | 0.189 | 0.266 |
| M4 Max | hull | 2.706 | 2.027 | 1.33× | 2.894 | 4.352 |
| M4 Max | points | 0.362 | 0.368 | 0.98× | 6.139 | 2.133 |
| M4 Max | distance | 0.587 | 0.580 | 1.01× | 0.335 | 0.271 |
| GB10 | area | 5.128 | 0.619 | 8.28× | 0.098 | 0.036 |
| GB10 | centroid | 9.161 | 7.798 | 1.17× | 0.211 | 0.452 |
| GB10 | hull | 2.983 | 1.990 | 1.50× | 3.145 | 4.343 |
| GB10 | points | 0.354 | 0.350 | 1.01× | 7.179 | 1.835 |
| GB10 | distance | 0.572 | 0.561 | 1.02× | 0.401 | 0.294 |

Speedup divides the old blood-geo median by the new one. The other columns use the same
executable as geo 0.5.6 (`3397b14`). The Apple M4 Max ran macOS and the NVIDIA GB10 ran Linux ARM64.
The largest gain was area. BloodGeo and GEOS still finished area, centroid and distance faster.
The hull and point tests favored blood-geo on both processors. Point and distance code did not
change. The small differences on those two workloads do not establish a speedup.

## Inputs and checks

The fixture is the first 32 single-polygon, single-ring records in each of three size bands from
`zenc-geo/data/pip/zones.csv`. The bands are 50–150, 300–600 and 1,000–2,500 coordinates inclusive.
The script removes the MultiPolygon wrapper and preserves the polygon WKB bytes. The 96 valid rings
have 67,257 coordinates including closure. The SHA-256 of the generated length-prefixed data is
`8c2ae1a5a87121fa51583540f3a73b1a3ccb43c20b92adb9356517f86e1aeb84`.

* Area and centroid use planar XY. Python recomputes integer shoelace sums and first moments for
  each zone. All 96 blood-geo areas and 192 centroid coordinates matched the rounded quotients exactly.
  Both libraries also agreed with GEOS to 1e-10 absolute error for each area and centroid ordinate.
* Every blood-geo hull passed GEOS topological equality. BloodGeo hulls were checked by area.
  All engines returned 2,292 hull coordinates in total.
* Each envelope gets a 4 by 4 grid of cell centers. All 1,536 unprepared point intersections agreed
  individually with GEOS, including 778 hits. The distance probe is halfway up the envelope and
  one quarter of its width beyond the right edge. Every distance agreed within 1e-10.
* The point probes are synthetic. This distance workload uses points, unlike the zigzag line test.
  These results say little about holes, collections, highly mixed scales or prepared queries.

## Repeat the test

Start in blood-geo with sibling BloodGeo and zenc-geo checkouts. Install the Blood compiler,
Python 3 and GEOS development libraries. Use a fresh workspace for each revision.

```sh
here=$PWD
work=$(mktemp -d)
python3 results/zones/setup.py "$work/run"
cd "$work/run"
python3 "$here/results/zones/sample.py" "$here/../zenc-geo/data/pip/zones.csv"
blood build smoke.main -o compare
./compare real zones.bin 15 > rounds.csv
python3 "$here/results/zones/check.py" rounds.csv
```

For the 0.5.5 baseline, replace only the temporary geo package before building.
From the temporary run directory, use `git -C "$here" archive 1725e5b geo | tar -xf -` with a fresh
copy containing the same file set. Keep the same smoke harness and zone bytes.

## Release checks

The Mac ran the WKB, relation, exact and repair checks with seeds 56101, 56102 and 56103
for area, centroid and hull respectively. The final exact run found zero wrong answers
in 31,208 pairs and 90,046 validity checks. Repair reported zero mismatches and three
cases classified by its judge as incorrect GEOS areas. The relation comparison records
disagreements, including invalid and nonfinite inputs. See [known cases](../../docs/known.md)
for how the exact judge resolves finite valid cases.

All 81 workspace tests and the examples passed on both processors. Separate local stress
runs compared 2,000 point clouds with a full sort and 3,000 mixed-scale rings with the integer
sums. The ordered hull vertices and checked measurements agreed.
