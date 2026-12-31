# Polygon centroid in 0.5.9

Repeat the [96-zone comparison](README.md) with 31 measured passes after two warmups.
Use `0245946` for 0.5.8. Both builds use the same 67,257 input coordinates. The
[CSV](centroid.csv) includes minimum times and checksums. Each system ran the old build,
the new build twice, then the old build again. The table averages the two batch medians
per build in milliseconds. BloodGeo 0.1.13 and GEOS 3.15.1 columns use the new build.

| CPU | 0.5.8 | 0.5.9 | Speedup | BloodGeo | GEOS |
|---|---:|---:|---:|---:|---:|
| Apple M4 Max | 0.8240 | 0.2394 | 3.44× | 0.2001 | 0.2496 |
| NVIDIA GB10 | 0.9050 | 0.2376 | 3.81× | 0.2917 | 0.4349 |

In a separate instrumented Mac run, the [ordinary product pass](../../docs/moments.md)
accepted 56 polygons. Seven more tried it and needed a retry. The remaining 33 went
straight to split products. The split pass accepted 38 of those 40, leaving two for
the exact fallback. The public API still returns one point or the same empty or error
result as before.

The threshold for trying ordinary products is a performance choice. In separate Mac
trials with the same input, restricting the span to 1/64 of the first coordinate took
0.269 ms. The 1/32 and 1/16 options both took about 0.242 ms. Skipping the ordinary
pass entirely took 0.292 ms. These results concern compact single shells. Multiple
rings still use the per-ring algorithm introduced in 0.5.8.

## Accuracy

On both CPUs all 192 centroid ordinates matched the independently rounded integer
reference. They also passed the existing absolute tolerance of 1e-10 against GEOS.
The Mac and Linux ARM64 release builds and the Mac development build matched the
integer areas and centroid coordinates of 19,998 additional nonzero rings. The arithmetic
stress test generated 20,000 vertex sequences with seed 59001 and skipped two zero-area
sequences for the quotient comparison. These included signed offsets, varied scales,
odd and even edge counts and rings either side of the size cutoff. The sequences test
arithmetic and can self-intersect. The unit tests separately cover degenerate inputs and
a midpoint that must round to even.
