# Polygon area and centroid in 0.5.7

## What changed

For a closed ring, collect the two terms of the [shoelace formula](https://mathworld.wolfram.com/PolygonArea.html)
that contain each x. Twice the signed area is the sum of
`x[i] * (y[next] - y[previous])`. Each distinct position in the ring contributes once.
The last stored coordinate repeats the first and is left out of that loop.
If the difference is exact this needs one product per vertex. Otherwise a second product accounts
for the part lost in subtraction.

The [JTS centroid algorithm](https://locationtech.github.io/jts/javadoc/org/locationtech/jts/algorithm/Centroid.html)
weights triangle centers by signed area. With the origin as the third vertex, an edge from
`(x,y)` to `(u,v)` contributes `(x+u) * (x*v-y*u)` to the x numerator.
The y numerator uses `y+v`. Divide both totals by three times the sum of the edge determinants.
We now combine the two leading products and their two errors separately. We also combine the
endpoints before multiplication. With an exact addition the corresponding error term is zero
and we can skip its products.

## Accuracy

[Ogita, Rump and Oishi](https://ogilab.w.waseda.jp/ogita/math/doc/2005_OgRuOi.pdf)
describe error-free transformations for sums and products. The [2025 ARMv8 study](https://doi.org/10.3390/math13020270)
examines the cost of compensated dot products. The [2026 multiword arithmetic paper](https://arxiv.org/abs/2606.20863)
discusses representing a number as a sum of machine words. We used the arithmetic ideas with the
existing portable product split. No architecture-specific instructions or changes to robust predicates
are required.

TwoSum returns a rounded sum and the exact residual. We multiply every nonzero part separately.
For example, if the two x values are 1 and 2⁻⁵⁴, using only their rounded sum would discard the
second coordinate. All moderate inputs are multiples of 2⁻²¹⁹ and at most 10⁵⁰ in magnitude.
The products have degree at most three, so even the finest product grid of 2⁻⁶⁵⁷ stays in the
normal range. Four slots are a capacity limit. Any remaining error triggers a fresh integer
calculation. Holes, collections and extreme scales still use integers directly.

## Measurements

Median milliseconds per complete [96-zone batch](README.md), two warmups and 15 measured
passes per executable. Both versions used Blood 0.0.28. These are paired runs of 0.5.6
(`2ebe46d`) and 0.5.7. Follow the linked instructions with `2ebe46d` as the baseline revision.

| CPU | Operation | 0.5.6 | 0.5.7 | Speedup |
|---|---|---:|---:|---:|
| Apple M4 Max | Area | 0.546958 | 0.392958 | 1.39× |
| Apple M4 Max | Centroid | 7.685541 | 2.512917 | 3.06× |
| NVIDIA GB10 | Area | 0.616868 | 0.368594 | 1.67× |
| NVIDIA GB10 | Centroid | 7.794142 | 2.843009 | 2.74× |

On each CPU, all 96 areas and 192 centroid ordinates matched the independently rounded Python
integer reference exactly. All were within 1e-10 absolute error of GEOS. These timings cover
single shells. Speed depends on how many residuals survive and whether the integer fallback runs.
