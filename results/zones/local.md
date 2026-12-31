# Area and centroid in 0.5.8

[Raw timings](local.csv) give milliseconds per full batch, two warmups and 15 measured passes.
The baseline is 0.5.7 (`9579bab`). Each processor used one CPU thread and Blood 0.0.28.
Input parsing, geometry construction and validation were outside the timer.

## Single shells

Follow the [96-zone instructions](README.md) using 9579bab as the baseline. BloodGeo 0.1.13
and GEOS 3.15.1 columns use the same executable as 0.5.8. Speedup is the old blood-geo
median divided by the new median.

| CPU | Operation | 0.5.7 | 0.5.8 | Speedup | BloodGeo | GEOS |
|---|---|---:|---:|---:|---:|---:|
| M4 Max | area | 0.3535 | 0.1694 | 2.09× | 0.1063 | 0.0478 |
| M4 Max | centroid | 2.6150 | 0.8601 | 3.04× | 0.2085 | 0.2561 |
| GB10 | area | 0.3691 | 0.1778 | 2.08× | 0.0975 | 0.0352 |
| GB10 | centroid | 2.8304 | 0.9108 | 3.11× | 0.2919 | 0.4616 |

In separate Mac trials, always translating and keeping full expansions took 0.343 ms for area
and 3.063 ms for centroid. Checking a compensated estimate with a conservative division
error bound took 0.172 and 1.453 ms. Checking the [actual division residual](../../docs/moments.md)
instead made more centroid results eligible for early return. These exploratory runs were
separate builds. The table uses a fresh pair of release builds.

## Multiple rings

The second batch contains 60 valid MultiPolygon records with 108 shells, 13 holes and
78,303 coordinate pairs including closure. Pair consecutive polygons from the single-shell
batch into 48 two-member MultiPolygons. Append the 12 single-member MultiPolygons with
holes whose original WKB is at most 48,000 bytes from the same zones.csv in file order.
Keep the original coordinate bytes and little-endian length prefixes as in sample.py.
The resulting file has SHA-256
`14eced935ea853ec5c48ecab2c0fd45dbd8d715a8ae58f7061c7df31c028059b`.
A separate smoke harness timed the same area and centroid loops on these prebuilt geometries.
Only blood-geo was timed on this batch.

| CPU | Operation | 0.5.7 | 0.5.8 | Speedup |
|---|---|---:|---:|---:|
| M4 Max | area | 8.9121 | 0.3793 | 23.49× |
| M4 Max | centroid | 16.1348 | 2.8946 | 5.57× |
| GB10 | area | 5.8526 | 0.3986 | 14.68× |
| GB10 | centroid | 10.7913 | 3.1528 | 3.42× |

## Correctness checks

On both CPUs all 156 areas and 312 centroid ordinates matched the independently rounded
Python integer calculations exactly. For multiple rings the reference uses one scale for
all vertices, normalizes each winding and subtracts holes before rounding. The largest
absolute difference from GEOS on the second batch was below 5 × 10⁻¹³. All single-shell
results passed the existing 10⁻¹⁰ absolute tolerance.

An additional Mac stress run checked 10,000 nonzero rings against integer sums, including
cases either side of the 16,384-coordinate limit. It exercised arithmetic on arbitrary vertex
sequences without assuming polygon validity. The exact predicate and validity checks with
seeds 58001 and 58002 found zero wrong answers. Both repair checks reported zero unexplained
mismatches. See [known cases](../../docs/known.md) for how GEOS disagreements are evaluated.
