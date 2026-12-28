# Smoke test: can Blood do geometry with the bits of GEOS?

**Result: go.** Measured on 2026-12-28 with Blood 0.0.25, GEOS 3.15.1 and Apple clang 21, on an Apple M4 Max with macOS 27.3.1.
Run it again with `./smoke.sh`. The raw times are in [smoke-times.csv](smoke-times.csv).

| # | Check | Result |
|---|---|---|
| A | check, lint, test, two builds | Clean. The first test run took 1.0 s, and one after a small edit 0.8 s |
| B | Orientation, ring direction and segment intersection against GEOS | **0 different bits** in 2 × 10,000,000 cases (seeds 1 and 2), in release and dev builds. No fused instruction in either program |
| C | Native code against Zen C, 10,000 polygons with 64 vertices | Same checksums. 0.97× to 1.29× the Zen C time |
| D | GEOS called from Blood, against GEOS from Zen C | Same checksums. 0.87× to 1.05× |
| E | Point in polygon on threads | Same count. 3.9× on 4 threads, 11.8× on 16 |
| F | WKB that is cut at each byte, not closed, not finite, of a wrong type or with a wrong count | An error each time, never a trap |

## Times

Median of 3 rounds, in ms. 10 passes per round, or 5 for the two GEOS programs.

| Operation | Blood | Zen C | Ratio |
|---|---|---|---|
| Load WKB | 0.686 | 0.547 | 1.25× |
| Area | 0.361 | 0.348 | 1.04× |
| Centroid | 0.518 | 0.523 | 0.99× |
| Convex hull | 22.428 | 17.421 | 1.29× |
| Point in polygon | 62.933 | 64.621 | 0.97× |
| GEOS load | 6.207 | 5.916 | 1.05× |
| GEOS area | 0.355 | 0.409 | 0.87× |
| GEOS intersection | 643.981 | 647.680 | 0.99× |

- Blood checks indexes and overflow here. Zen C does not.
- Load was 1.99× at first. It now has a separate pass for the finite test, as in Zen C, and `Vec.filled` in place of `push`.
- Times under 1 ms change by some 20 % between runs. In three other rounds, area was 1.25×.
  GEOS load is at its limit of 1.05×, so don't read much into that one.

## Does the check itself work?

- One flipped bit in the answers is found.
- A copy of the library with a fused multiply-add in two places fails check B, by bits and by instructions, and `smoke.sh` exits with 1.

## What this does not show

- Only the arithmetic is compared bit for bit. The predicates (`relate`) don't exist yet.
- One Mac. Nothing ran on Linux.
- The kernels take polygons with one ring. The data is synthetic.
