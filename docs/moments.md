# How polygon measurements round

A projected parcel can have coordinates near (500000, 4200000) and edges just a few metres long.
For a single shell, work in local coordinates when the endpoints of an axis have the same
sign and lie within a factor of two. By Sterbenz's lemma every difference between two
coordinates on that axis is exact. This includes subtraction of the first vertex or a
representable midpoint inside the envelope. On a wider axis the centroid's split-product
pass uses the original coordinates. Area goes straight to expansion arithmetic in that case.

For example, the rectangle from (500000, 4200000) to (500012.5, 4200008.25) has area 103.125
and centroid (500006.25, 4200004.125). Both results include the full precision of the input doubles.
When the origin is the first vertex, the first and last edges have zero triangle determinants.

## Centroid passes in 0.5.9

For a moderate single shell with 4 to 16,384 stored vertices, including closure, try the
following passes in order. Both estimated coordinates have to pass the division check below.

1. For at least 16 vertices and a span on each axis at most 1/32 of the absolute first
   coordinate, use the bounding-box midpoint and ordinary products. These two cutoffs
   avoid a second scan on shapes unlikely to pass. They do not decide accuracy.
2. Use split products with the first vertex as origin on eligible axes and zero elsewhere.
   For example, a ring spanning longitude zero can still translate its latitude.
3. Use the original exact expansion and integer paths if neither estimate is conclusive.

Both estimate passes read two consecutive edges at a time from separate x and y arrays.
Each SIMD lane keeps a leading sum and a correction for each of the three moments. If one
edge remains, the other lane repeats the closing vertex. This gives a zero determinant
without an out-of-bounds read. TwoSum merges the lane totals before division.

### Ordinary products

For translated endpoints (x,y) and (v,w), use x(w−y) − y(v−x). Both neighbor differences
are exact. For short edges this keeps the products smaller than xw and yv. Let A be the
sum of absolute product magnitudes over all edges, and R the greatest absolute local
coordinate on the axis being measured. Let u = 2⁻⁵³.

* Each product and the subtraction introduce at most two rounding steps along any path
  to a determinant. Their combined absolute error is bounded by ((1+u)²−1) A in real
  arithmetic, below 2.01u A.
* Including the endpoint addition and final multiplication gives four steps for a
  numerator. Its error is at most 2R ((1+u)⁴−1) A, below 8.01u R A.
* The computed magnitude sum includes rounded products, lane additions and a final
  reduction. Its relative error stays below 0.00000000001 at the vertex limit.
  Add 2.6 × 10⁻¹⁶ times this sum to the accumulation bound below and use S = 4R
  for the corresponding numerator. That covers both estimates and rounding the bound.
  Four times R also covers the full span.

## Split products and accumulation

The fast path requires moderate coordinates and 4 to 16,384 stored vertices including closure.
Let n be that count, u = 2⁻⁵³ and X and Y the exact spans on translated axes or maximum absolute coordinates on untranslated axes. For the twice-area sum W use M = XY.
For the two first-moment sums use M = X²Y and M = XY² respectively. The absolute error bound
for each sum is **2 × 10⁻³⁰ n³ M**. A zero span gives zero area and cannot certify a centroid.
These limits apply to the operation order in geo/measure.blood.

* A difference is a multiple of 2⁻²¹⁹. Even the triple products stay in normal range.
  TwoSum retains the exact addition residual. The split product of two single doubles is exact
  as a pair. The area-only loop needs one such product per interior vertex.
* For a triangle determinant, the two product errors are each at most uXY. The leading
  subtraction residual is at most 3uXY. Adding the corrections costs less than 10u²XY.
  The resulting high and low parts have magnitudes below 3XY and 6uXY.
* An endpoint sum has high and low magnitudes below three spans and three u times the span.
  The leading product in the weighted sum is exact as a pair. The two mixed products have combined
  magnitude below 27uM. Their rounding, addition and addition to the leading product's
  residual cost less than 100u²M. Omitting the low-low product costs at most 18u²M.
  Propagating the determinant error costs at most 20u²M. Thus each term has error below
  140u²M, high magnitude below 10M and low magnitude below 40uM.
* At most n leading additions give a running high magnitude below 11nM since n u is below
  2 × 10⁻¹². Each exact addition residual is below 12nuM. Combining it with the low term
  costs at most 22nu²M per step for n ≥ 4. Summing those corrections costs less than
  24n³u²M in total by the usual n u / (1 − n u) summation bound. Including the per-term
  errors gives less than 40n³u²M. For SIMD, the two lanes together still process at most
  n terms. The leading merge is exact as a pair. Each correction subtotal is below
  23n²uM, so adding the two corrections and the merge residual costs less than
  100n²u²M. With n ≥ 4 this keeps the total below 65n³u²M. The implemented coefficient
  exceeds 160u². Ordinary products use the same compensated addition with zero input
  corrections and the extra product bound above.

For area, combine the two parts of W with TwoSum. The residual magnitude plus the bound
must be strictly below half the distance to the preceding double in magnitude. This uses
the narrower gap at powers of two. Halving the certified magnitude is exact.

## Checking division

For centroid, write B for the bound on W and S for the axis scale defined for each pass. The bound on the local
numerator N is BS. The rounded leading part of W must exceed 1024B in magnitude.
Thus three times the true weight magnitude exceeds 2.99 times the leading magnitude,
even allowing for the rounding of W.

Use a double-double quotient and origin addition to propose a global coordinate q.
Only the residual decides whether to accept it. Require the shift d = origin − q to be exact.
Form N + 3dW from the estimated pairs with an exact four-slot expansion. The sum of
absolute component magnitudes bounds its absolute value. Add B(S + 3|d|) for the input
uncertainty and divide by the conservative denominator above. The slack from using 2.99
covers rounding in this short bound calculation. Accept q only if this radius fits strictly
inside the narrower half gap. A tie, a full expansion or a near-zero weight triggers fallback.

For example, a rectangle one representable step wide at x = 1 has its center exactly halfway
between doubles. The fast check declines the tie. Integer division rounds it to 1 by ties-to-even.

## Holes and multiple polygons

For multiple rings, accumulate each signed area and its first moments as four-component
expansions. Convert the components to integers on a common grid before adding the shells
and subtracting the holes. The grid spacing is 2⁻²⁵⁶ per coordinate, squared for areas and
cubed for first moments. Moderate coordinates need at most 219 fractional bits. For products
of degree two or three the extra space also accommodates the 52 trailing significand bits
read when converting a component. If an expansion fills, recompute just that ring with integers
on the same grid. Extreme coordinates use a grid chosen from the input instead.

For example, a 10 by 10 square centered at (5, 5) with a 2 by 2 hole centered at (2, 2)
has area 96 and centroid (5.125, 5.125) in either winding. The x numerator is
100 × 5 − 4 × 2 = 492 before dividing by 96. The y calculation is identical.
If all polygon area cancels, the existing line and point rules still apply.
