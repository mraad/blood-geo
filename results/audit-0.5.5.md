# Ponytail audit of geo 0.5.5

**What this repo does:** A pure Blood library answers geometry questions in memory. A command-line example joins points to zones. The audit assumes a single local process with parallel workers, untrusted WKB and CSV, up to 65,536 points in a batch and zones that can overlap heavily. The benchmark programs consume trusted fixtures.

## Must fix

1. **Rounding moved a nearest point off its segment** ([coordinate](https://github.com/mraad/blood-geo/blob/1725e5bddba87abc344caf102b7411a2bac42c84/geo/measure.blood#L103)).
   - **What this is:** A projection divides an integer coordinate numerator by a shared denominator.
   - **Problem:** For a vertical wall at x = 1,000,000,000,000,001 from y = 0 to 17, rounding the two integers first shifted x by 0.125. The regression test failed before the fix.
   - **Fix:** Divide in integer arithmetic and round the quotient once, including halfway values on the subnormal grid. Projections, crossings and centroids share the conversion.
   - **If we skip it:** A point 0.125 units from the wall can appear to lie on it. [Regression tests](https://github.com/mraad/blood-geo/blob/1725e5bddba87abc344caf102b7411a2bac42c84/geo/proximity_tests.blood#L85) cover the wall, a crossing and ties to even.

2. **Dense zone joins could exhaust memory** ([find_zones](https://github.com/mraad/blood-geo/blob/1725e5bddba87abc344caf102b7411a2bac42c84/examples/pip/main.blood#L83)).
   - **What this is:** Each CSV output row needs the number of matches and the first zone in input order.
   - **Problem:** With 65,536 points in each of 1,000 overlapping zones the old join returned 65,536,000 pairs. Two 64-bit indexes per pair alone take 1,000 MiB.
   - **Fix:** Keep one point index and consume matches from 32 zones at a time. The [CLI test](../examples/run.sh) checks 65 hits per point after 32 earlier misses. Workers now divide work by zone, so a single zone uses less parallelism.
   - **If we skip it:** A point batch can retain every hit until the full join returns. The output file remains protected by atomic replacement, but the process may run out of memory.

## Should fix

3. **Repeated exact calculations slowed nearest-pair searches** ([consider](https://github.com/mraad/blood-geo/blob/1725e5bddba87abc344caf102b7411a2bac42c84/geo/measure.blood#L254)).
   - **What this is:** Candidate distances are compared as exact fractions to distinguish nearly equal gaps.
   - **Problem:** Each challenger recomputed the previous winner's fraction. Updating the pruning distance also repeated the projection. Radius queries recomputed the squared radius.
   - **Fix:** Use common units, retain the winning fraction, and square a query radius once. This adds a coordinate scan to nontrivial queries. The benchmark includes both early hits and misses.
   - **If we skip it:** On the 4,096-sample GB10 workload, the nearest-points median was 17.27 ms before the change and 10.24 ms after it. Compare the initial rows from `git show 625de67:results/measures-gb10.csv` with the [updated rows](measures-gb10.csv).

**Verdict:** All three findings have fixes and checks. See [measurement results](measures.md) for limits of the timing comparison.

**Not checked:** Windows, concurrent writers to the same CSV path, peak memory at the full input limits, and every historical benchmark. The review traced the library inputs, measurements, index traversal, CSV writes and benchmark checks. It did not rederive the existing topology or repair algorithms.
