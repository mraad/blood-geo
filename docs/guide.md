# Guide

How to use `geo`, and how it works. All code here is also in [`examples/`](../examples), which `examples/run.sh` builds and checks.

**Contents:** [Start](#start) · [Make a geometry](#make-a-geometry) · [Convex hull](#convex-hull) · [Proximity](#proximity) · [Planar measurements](#planar-measurements) · [Ask a question](#ask-a-question) · [Read the matrix](#read-the-matrix) · [Prepare](#prepare) · [Join](#join) · [Threads](#threads) · [Geometry ingestion](#geometry-ingestion) · [Check and repair](#check-and-repair) · [Errors](#errors) · [How it works](#how-it-works) · [Limits](#limits)

## Start

You need Blood 0.0.30 with Clang 16 or later. The library and the examples don't need GEOS.

```sh
examples/run.sh
```

To use the library in a package of the same workspace, add it to `package.blood`:

```blood
deps: [Dep { name: "geo", caps: [.Scheduler] }]
```

In a project of your own, name the repository and the full commit, and then run `blood pkg lock`. It needs version 0.5.1 or later:

```blood
deps: [Dep { name: "geo", caps: [.Scheduler], source: .Git { url: "https://github.com/mraad/blood-geo.git", rev: "COMMIT", path: "geo" } }]
```

`.Scheduler` is for the threads of `geo.par_join` and `geo.Boxes.par_of`. The library can't read files, open a network connection or call C code.

## Make a geometry

From WKB, the binary format of databases and of GEOS:

```blood
let parcel = geo.Geom.from_wkb(bytes)?
```

### Bound a WKB record

Use a budget when the bytes come from a client. This budget fits a single point. A collection with a member exceeds the element limit.
An empty collection or line can fit too. Check `tree.elems()[0].kind` if your application requires a point.

```blood
let limits = geo.WkbLimits { max_bytes: 21, max_elements: 1, max_rings: 1, max_vertices: 1, max_depth: 1 }
let tree = geo.Geom.from_wkb_limited(bytes, limits)?
```

Each limit is inclusive. Zero allows none. The root counts as one element at depth one. All members share the same
budget. A point or line uses one ring slot, as does an empty polygon. Each shell and hole counts separately.
A closing vertex counts again. An empty point uses no vertices. The counts correspond to `elems()`, `rings()` and `xs()`.

An exceeded budget gives `Error.LimitExceeded`. The builder and both readers stop at depth 64 (`Error.TooDeep`).
A multipolygon at depth 64 can hold polygon leaves at depth 65, so a repaired polygon can round-trip.
An explicit `max_depth` still counts every level, including those leaves.
The ordinary `from_wkb` applies only the hard depth limit and format checks. If you match every `geo.Error` case,
include the new variant. Bound the input before buffering it, too. These limits cover parsing, not later joins or repair.

### Build from coordinates

In a polygon, give the shell first and then the holes. Repeat the first vertex to close each ring.

```blood
let b = geo.Builder.new()
b.begin(.Polygon)?
b.ring()?
for (x, y) in corners { b.vertex(x, y)? }
b.end()?
let parcel = geo.Builder.finish(move b)?
```

Collections nest, up to 64 levels: call `begin` for a member before the `end` of its container. Invalid geometries, such as a bow tie, are accepted.
They have no exact answer, and get that of the method of JTS and GEOS.

### Write WKB

The writer and the limited reader require version 0.5.3 or later. The writer returns an owned `std.bytes.Bytes`. Use `view_of()` to pass the bytes to a reader or a database driver.
Here the input is a self-crossing polygon. Repair produces two triangles in a multipolygon.

```blood
let fixed = bow_tie.repair()?
let encoded = fixed.to_wkb()?
let restored = geo.Geom.from_wkb(encoded.view_of())?
std.sys.Stdio.write_out("WKB round trip: same shape ${restored.equals(fixed)?}\n")?
```

Call `to_wkb()` on the original shape to keep it unchanged. Writing does no validation, repair or reprojection.
Both readers use the byte-order marker of each geometry. A collection can mix big-endian (XDR, marker 0)
and little-endian (NDR, marker 1) members. Any other marker gives `Error.NotSupported`.
The same resource limits apply across all members.

`to_wkb()` defaults to little-endian. Use `to_wkb_ordered(.BigEndian)` for a database or protocol
that requires XDR. The writer uses the chosen order throughout the record and keeps the original member order.

```blood
let xdr = fixed.to_wkb_ordered(.BigEndian)?
let decoded = geo.Geom.from_wkb(xdr.view_of())?
let ndr = decoded.to_wkb_ordered(.LittleEndian)?
```

The byte order changes only the encoding.
Coordinates keep their original double-precision bits. There is no SRID, Z or M.

- A polygon with just an empty shell uses zero rings. A container with empty members keeps them. A container without members uses a count of zero.
- An empty point uses two NaNs. A nonempty point built with two NaNs fails with `Error.NotFinite` because the reader would treat it as empty.
- WKB has no standalone linear ring. The writer encodes it as a closed LineString. Polygon rings stay rings.
- Each count must fit an unsigned 32-bit integer. A larger count gives `Error.BadCount` instead of truncating the output.

## Convex hull

`convex_hull()` wraps the vertices of every member in the smallest convex shape. It fills holes and
bridges gaps. In the [park example](../examples/main.blood), the lake becomes part of the hull.

```blood
let hull = park.convex_hull()?
let area = hull.area()?            // 100, including the lake
let inside = hull.covers(duck)?    // true
```

Empty input gives an empty collection. One distinct vertex gives a point. Collinear vertices give a
line joining the two extremes. Otherwise the result is a closed polygon without redundant collinear
vertices. At 64 vertices or more with moderate coordinates, the algorithm keeps four extremes
and sorts only points that can extend their hull, including candidates on a tied extreme edge.
It uses exact turns for both filtering and construction. Worst-case time is O(n log n) and space is O(n).
A NaN or infinity gives `Error.NotFinite`.

## Planar measurements

Version 0.5.4 adds five methods on `geo.Geom`. They use Cartesian XY coordinates. If coordinates are in metres,
distance and length are in metres and area is in square metres. Project longitude and latitude first if you need metric results.

| Method | Result | Empty geometry |
|---|---|---|
| `g.area()?` | Sum of polygon shell areas minus hole areas, regardless of winding | `0.0` |
| `g.length()?` | Length of lines and standalone linear rings | `0.0` |
| `g.perimeter()?` | Line length plus polygon boundaries, including holes | `0.0` |
| `g.centroid()?` | `Option<geo.Point>` with the center of mass | `.None` |
| `g.distance(other)?` | `Option<f64>` with the minimum separation, zero if the shapes intersect | `.None` if either is empty |

The [example park](../examples/shapes.blood) is a 10 by 10 square. A 2 by 2 lake in its center is a hole.
The duck floats at the center of the lake.

```blood
let park = park()?
let duck = shape(.Point, [5.0, 5.0])?
let land = park.area()?            // 100 - 4 = 96
let paths = park.length()?         // 0, the park has no line members
let fence = park.perimeter()?      // 40 around the park + 8 around the lake
if park.centroid()? is .Some(c) && park.distance(duck)? is .Some(d) {
    std.sys.Stdio.write_out("center (${c.x}, ${c.y}), distance to shore $d\n")?
}
```

The center is (5, 5), outside the land. The duck is one unit from the nearest shore. A point on land or on the shore
has distance zero. The centroid can also fall outside a concave polygon or between separate parts.

**Collections.** Totals count each member once, even when members overlap. Empty members contribute nothing.
For the centroid, polygons with area take precedence over lines and points. With no area, the method weights
segment midpoints by length. If all segments have zero length, it averages the points, counting each collapsed
line or ring as one point. A standalone linear ring counts as linework.

**Precision and cost.** All methods reject NaN and infinity with `RelateError.NonFinite`. Check validity before
measuring invalid polygons. Measurements do no repair or union. For compact single shells, area and centroid first
try a [local calculation with an error bound](moments.md). Centroid processes pairs of edges
and retries with split products when ordinary products cannot establish both coordinates. When that check is inconclusive, moderate inputs keep
the running sums in four floating-point slots. Area pairs each x with the difference of its neighboring
y values. Centroid combines the two endpoint coordinates for each axis and keeps any rounding error as
a separate term. For example, the exact sum of 1 and 2⁻⁵⁴ needs two terms. If a residual does not fit, the entire
ring restarts with integers. For holes and multiple polygons, each ring gets its own expansion and
the signed contributions combine on a common integer grid. Extreme coordinates use integers directly.
All paths round once, so a unit square at (1e12, 1e12) still has area 1. Lengths use a scaled hypotenuse and compensated addition.
Results round to `f64` and can overflow to infinity or underflow to zero. Use `intersects` for a topological decision.

Area, length, perimeter and centroid take linear passes over the geometry. Distance checks `intersects` first
and propagates any relation error. For disjoint shapes, it looks for the nearest point or segment in both
directions. For example, `road.distance(park)?` can find the shortest gap halfway along a road segment.

With at least 10 query vertices and 64 target vertices, the search builds a temporary packed tree of
segment and point boxes. It visits the nearest box first and skips boxes farther away than the best gap.
Small inputs use a direct scan. The index uses linear extra space. Overlapping boxes can still require
quadratic time. Bound input sizes before measuring large pairs.

Run `blood test geo smoke` with GEOS installed to check the fixed examples and the GEOS comparisons.

## Proximity

`dwithin` asks whether two shapes are at most a given distance apart. It can skip entire boxes and
stop on the first qualifying pair. For the duck in the lake, the nearest shore is one unit away.

```blood
let near = duck.dwithin(park, 1.0)?       // true, including the boundary
let closer = duck.dwithin(park, 0.99)?    // false
```

A zero radius tests intersection. A negative radius or an empty input gives false. A nonfinite radius
or coordinate gives `RelateError.NonFinite`. Threshold comparisons use exact squared distances. For example,
a point at (1, 1e-100) is outside a unit circle at the origin even though its distance rounds to 1.

The two coordinates returned by `nearest_points` follow argument order. An empty input gives
`.None`. The pier below is in the lake, halfway between its nearest shore and the duck.

```blood
let pier = shape(.Point, [4.5, 5.0])?
if pier.nearest_points(park)? is .Some((p, q)) {
    std.sys.Stdio.write_out("pier (${p.x}, ${p.y}), shore (${q.x}, ${q.y})\n")?
}
```

Here `p` is (4.5, 5) and `q` is (4, 5), inside a boundary segment. Intersecting geometries return
the same shared point twice. If several pairs minimize the distance, any one can be returned.
Projections and proper crossings round each exact coordinate once, with ties to even. Use `distance` for the gap
and `dwithin` to test a threshold directly.

## Ask a question

| Call | True if |
|---|---|
| `a.intersects(b)` | they have a point in common |
| `a.disjoint(b)` | they have none |
| `a.contains(b)`, `b.within(a)` | no point of `b` is outside `a`, and their interiors meet |
| `a.covers(b)`, `b.covered_by(a)` | no point of `b` is outside `a` |
| `a.touches(b)` | they meet, but their interiors don't |
| `a.crosses(b)` | their interiors meet in a part of lower dimension, for example a road through a parcel |
| `a.overlaps(b)` | same dimension, they share a part, and each also has a part of its own |
| `a.equals(b)` | they are the same set of points |

`contains` and `covers` differ on the boundary: a park covers its fence, but doesn't contain it.

## Read the matrix

`a.relate(b)` gives the DE-9IM matrix as 9 symbols, row by row. The rows are the interior, boundary and exterior of `a`, and the columns those
of `b`. Each symbol is the dimension of the common part: `0` for points, `1` for lines, `2` for areas, `F` for nothing.

A road through a park gives `1F20F1102`: the interiors share a line (`1`), and the road also lies outside the park (the last row).

`a.relates_as(b, "F***1****")` compares it with a pattern. `T` is any dimension, and `*` is anything. This pattern is "next to each
other": the interiors don't meet, and the boundaries share a line.

Use exactly nine bytes from `TF*012`. A short pattern such as `"T*"` raises `BadPattern` even for disjoint geometries.
For compatibility with GEOS, lowercase `t` and `f` are accepted but always make the pattern return false.

## Prepare

For many questions about one geometry, prepare it. `prepare` takes the geometry, so pass a `clone()` if you still need it.

```blood
let zone = geo.Geom.prepare(move parcel)
for p in points { if zone.contains(p)? { .. } }
```

A prepared geometry has the same functions and gives the same answers. [benchmarks.md](benchmarks.md) has the gain. It is large for geometries
with many vertices, and small for simple ones.

For a point that isn't a geometry yet, `zone.contains_point(x, y)` gives the same answer as `contains` without making one.

## Join

`geo.join` finds the pairs of two lists for which a question is true. A tree over the envelopes leaves out the pairs that can't meet.

```blood
let pairs = geo.join(plots, trees) { i, j => plots[i].contains(trees[j])? }?
```

`i` is an index in `plots` and `j` one in `trees`. The question can use a list of prepared geometries, or any other test, but it must be false for
geometries whose envelopes don't meet. So don't ask for `disjoint`, or for `equals` of empty geometries.

`geo.par_join` does this on threads, for one of the ten named questions:

```blood
let pairs = geo.par_join(plots, trees, .Contains)?
```

It builds the second list's index once. It prepares geometries of the first list in groups of up to 128,
then releases their indexes and candidate lists. Put the larger shapes in that first list.
The returned vector still holds all matching pairs. For dense joins, call it on slices and consume each result
before starting the next slice. The pairs come in the order of the first list, and are the same for each number of
threads. For a question of your own, make the tree with `geo.Boxes.par_of`, and ask `boxes.near(g)` in each task.

[`examples/pip`](../examples/pip/main.blood) finds the polygon of each point for two files:

```sh
examples/run.sh                                        # also builds target/pip
target/pip examples/pip/sample target/result.csv       # or your own zones.csv and points.csv
```

### Point and zone files

Use the exact headers `id,name,wkb` for zones and `id,label,wkb` for points. Each record occupies one line.
The first field is a nonempty, unquoted ID of at most 256 bytes. The middle text can contain commas.
The last field is a hexadecimal polygon or multipolygon in the zones file and a hexadecimal point in the points file.
For example, this is a complete points file for the [sample zones](../examples/pip/sample/zones.csv).

```csv
id,label,wkb
1,tree,010100000000000000000000400000000000000040
```

The example holds up to one million zones in memory, with a combined row limit of 512 MiB.
Each zone allows up to 16 MiB of WKB, one million vertices, 65,536 elements and 65,536 ring slots.
A zone line allows twice the WKB size for hex plus 4,096 bytes. A point line allows 4,096 bytes
including its 42 hex digits. Points are processed in batches of 65,536 and results keep input order.
The CLI builds one point index per batch. It counts hits from up to 32 zones at a time and retains only
the count and first zone for each point between groups. Parallel work is divided by zone.

Choose a separate result file. The program refuses links to either input and all symbolic link outputs.
A new result is private (0600). Replacement keeps the existing POSIX permission bits.
For example, a result set to 0640 stays group-readable even under a 0077 umask.
The program sets the mode on the staged file after all batches succeed, before renaming it. On a bad row, check the reported file
and line number, fix the row and rerun. A failed batch leaves the previous result intact.

## Threads

Geometries and prepared geometries never change, so tasks can share them. `std.tasks` divides the work:

```blood
let answers = std.tasks.par_map_dynamic(points, 256) { p => try zone.contains(p) }
```

Each answer is a `Result`. The order is that of the input. 256 is the number of items that a thread takes at once: use fewer for large
geometries.

## Geometry ingestion

Use `geo.ingest_wkb` before a join or measurement when the WKB comes from outside.
The low-level readers still accept structurally sound but topologically
invalid input. They do not silently repair it.

| Mode | Valid input | Invalid input |
|---|---|---|
| Strict | Accept unchanged | Reject |
| Repair | Accept unchanged | Try to repair topology, then validate the result and check its bounds |
| Audit | Report only | Report only |
| Quarantine | Accept unchanged | Mark for separate storage |

Only accepted and repaired records return geometry. Audit returns no geometry,
even on success. In quarantine mode, save the original bytes, record ID and
diagnostic when the status is `.Quarantined`. The library performs no file I/O.
A bad policy, such as inverted bounds, rejects the call in every mode.

The parser enforces the supplied input budgets first. Malformed bytes,
non-finite coordinates and coordinates outside the optional inclusive
rectangle never enter repair. A point encoded with two NaNs means an empty
point. Empty geometries are valid. The CSV point-in-polygon example uses
strict mode and additionally requires one coordinate per point. A failed
row stops the join and preserves the previous result.

For example, use these limits for one record of longitude and latitude data.

```blood
let limits = geo.WkbLimits { max_bytes: 1048576, max_elements: 1024,
    max_rings: 4096, max_vertices: 50000, max_depth: 16 }
let policy = geo.IngestPolicy.strict(limits)
policy.bounds = .Some(geo.Rect { x0: -180.0, y0: -90.0, x1: 180.0, y1: 90.0 })
policy.mode = .Repair
policy.clearance = 0.000001
policy.max_checks = 100000
let report = geo.ingest_wkb(bytes.view_of(), policy)
```

Choose `.Strict`, `.Repair`, `.Audit` or `.Quarantine`. Read `report.status`,
`report.error` and `report.issue`. A decoding or repair error carries its
original error code. Use `report.geometry` only when it contains a value.

For a bow tie with vertices (0,0), (2,2), (2,0), (0,2), (0,0), strict mode
reports a self-intersection. Repair returns two triangles of total area 2
and retains the original issue. Check the output type and emptiness before
using it. Repair can split a polygon or discard collapsed parts. Input
budgets do not bound the size or running time of a repair.

Warnings describe the original record after the coordinate checks. They
never move coordinates or reject a valid geometry.

- `extreme` flags any nonzero coordinate with magnitude below 1e-50 or above 1e50.
- `clearance` is a finite distance in XY units. Zero disables the scan.
  A positive value tests vertices against segments and isolated points in
  the same record, including across rings. Shared endpoints alone do not
  trigger a warning. Short nonzero edges also count. For example, the line
  (0,0), (4,0), (2,0.125) sets `near` at 0.125 but not at 0.124.
- `max_checks` bounds the number of visits, including incident edges and
  empty rings. The scan stops at the first hit. If the budget runs out
  first, `incomplete` is true and a false `near` is inconclusive. This
  diagnostic does not test other records or guarantee agreement with GEOS.

### Read the policy report

Start in strict mode when a rejected record should stop a load. Use audit
to count problems before importing a file. To keep loading the good rows,
use quarantine and route each flagged row to a separate destination.

The following check uses the same WKB bytes twice. Assume `bytes` holds
the bow tie above and `policy` has the limits from the example. Both calls
should report the same issue. Neither call changes the input.

```blood
policy.mode = .Audit
let audit = geo.ingest_wkb(bytes.view_of(), policy)
assert audit.status == .Audited && audit.geometry is .None
assert audit.issue is .Some(.SelfIntersection { ring: 0 })

policy.mode = .Quarantine
let flagged = geo.ingest_wkb(bytes.view_of(), policy)
assert flagged.status == .Quarantined && flagged.geometry is .None
assert flagged.issue == audit.issue
```

| Input and mode | Expected report | What to do |
|---|---|---|
| Valid point, audit | `.Audited`, no error, no geometry | Count it as valid. |
| Bow tie, quarantine | `.Quarantined` with a self-intersection | Save the ID, original WKB and issue together. |
| Bow tie, repair | `.Repaired` with the original issue and a valid output | Check for a multipolygon before using it. |
| Bow tie with a four-vertex budget, repair | `.Rejected` during decoding | Count the closing vertex. This ring needs five. |
| Valid line with a small gap, strict | `.Accepted`, possibly `near` | Inspect the warning without changing the line. |

Check the status first. An empty error field alone does not authorize use
of a geometry. An invalid policy is a configuration error, even in
quarantine mode. Correct the settings before processing more rows.

The [CSV example](../examples/pip/main.blood) stops on the first bad row. The
[repair example](../examples/main.blood) shows how to use a repaired record.

## Check and repair

For an existing geometry, call the individual checks directly.

```blood
let degrees = geo.Rect { x0: -180.0, y0: -90.0, x1: 180.0, y1: 90.0 }
if !parcel.fits(degrees) { .. }                       // a coordinate is outside the limits, NaN or infinite
let good = if parcel.is_valid()? { parcel } else { parcel.repair()? }
```

| Call | Result |
|---|---|
| `g.fits(limits)` | Whether all coordinates are finite and in `limits`. Checks each ring envelope, even for holes outside the shell |
| `g.is_valid()` | Whether `g` follows the OGC rules, without rounding |
| `g.validation_issue()` | The first broken rule, or `.None` if valid |
| `g.repair()` | A valid geometry. A valid `g` comes back as it is |

`repair` uses the rules of the "structure" method of `GEOSMakeValid`:

- A ring covers the area that it goes around. A bow tie becomes two triangles.
- A hole is taken out of its shell. A hole outside its shell becomes a polygon.
- The parts of a multipolygon are joined.
- Points with a NaN or an infinity, and parts of an area without a width, are left out.

A repair changes the geometry, so it can change answers. Look at what you get before you use it.

### Find a validation problem

Use `validation_issue` instead of calling `is_valid` first. Both use the same checks and stop at the first problem.
This example from [examples/main.blood](../examples/main.blood) identifies the self-intersection of a bow tie.

```blood
if bow_tie.validation_issue()? is .Some(issue) {
    std.sys.Stdio.write_out("bow tie issue: $issue\n")?
}
```

All indexes start at zero and refer to the original geometry, including empty members. For a collection,
they continue across members. Ring indexes refer to `g.rings()`, including the slots for points and lines.
Element indexes refer to `g.elems()`. A polygon's shell is at its `first_ring`.

| `geo.ValidationIssue` | What to inspect |
|---|---|
| `NonFiniteCoordinate` | `xs()[vertex]` and `ys()[vertex]` contain a NaN or infinity in at least one ordinate |
| `TooFewPoints` | `ring` has too few vertices after counting consecutive duplicates once |
| `SelfIntersection` | `ring` crosses, overlaps or touches itself |
| `RingIntersection` | Rings `first` and `second` cross or share a segment |
| `HoleOutsideShell` | The hole at `ring` falls outside its shell |
| `NestedHoles` | Hole ring `inner` lies in hole ring `outer` |
| `NestedShells` | Polygon element `inner` lies inside polygon element `outer` |
| `DisconnectedInterior` | Touching rings divide the interior of polygon `element` |

The order of checks can change. Use the reported indexes to inspect the input. The library never needs to
round a crossing to report a ring. A malformed record, such as an open polygon ring, fails during construction
before validation. A failed check propagates `RelateError`. Only `.None` means the geometry passed.

## Errors

| Error | Cause |
|---|---|
| `geo.Error` | The geometry can't be made: bytes are missing, a ring isn't closed, a count is wrong. The cases have comments in `geo/geom.blood` |
| `RelateError.NonFinite` | The answer needs a point with a NaN or an infinity |
| `RelateError.BadPattern` | The pattern has a length other than nine bytes or contains an unknown symbol |
| `RelateError.Degenerate` | An edge without a direction, or a node without edges |
| `RepairError.OutOfRange` | The geometry isn't valid, and a coordinate other than 0 is below 1e-50 or above 1e50 without its sign |
| `RepairError.Unsettled` | Rounding makes the edges cross again after each cut. It is very rare |

## How it works

The method is RelateNG by Martin Davis, as in JTS and GEOS. Each step can decide the answer, and then the rest is left out.

1. **Envelopes.** Boxes that don't meet decide most predicates at once.
2. **Dimensions.** A line can't contain a polygon.
3. **Points and vertices.** Points, line ends and one vertex of each ring are located in the other geometry. A ray to the right counts
   crossings. If the usual arithmetic can't tell the side of an edge, exact integers do.
4. **Edges.** Edges are grouped into chains that go in one direction, so the envelope of any part of a chain is that of its two ends. A tree over
   the chains finds the pairs that can meet. A chain is near the next one of its ring, so the tree needs no sort, except for a shape with
   64 or more rings and lines, or where GEOS's order changes the result (infinite and NaN coordinates). Two edges with boxes that don't meet are left out before the exact test.
   A crossing keeps its two edges, because its rounded point can be on the wrong side of a third edge.
5. **Nodes.** Where edges meet, they are sorted by angle, and the areas between them give the last cells of the matrix.

For `relate` of two polygons, most cells are soon at their highest value. A later node then only counts if the two boundaries can share a line there.

There is no graph of the whole geometry, so invalid input doesn't stop it.

`Geom.prepare` keeps the work for one geometry: its chains and their tree, a table of its vertices, and its polygon edges sorted into
slabs by height. A ray then looks only at the edges at its height, also if the geometry has thousands of parts.

`repair` cuts all edges where they meet, and sorts the edges around each point. A walk over the faces between the edges keeps count of how
often each ring goes around a face. That count tells which faces are in the area, and their edges make the new rings.

### Why the predicates are exact

- Each decision is the sign of a small calculation. The usual arithmetic decides if the result is larger than a bound for its error. If not, integers without
  a limit give the sign (`geo/exact.blood`).
- Shapes with very large or very small coordinates are first multiplied by a power of 2, which changes no digit.
- `parity/exact.py` finds the matrix in another way: from its definition, with exact fractions. `parity/exact.sh` compares the 42 answers for each pair, plain
  and prepared, and also `is_valid`.

This holds for valid shapes with finite coordinates. [known.md](known.md) has the cases where GEOS is wrong.

A repair has to make new points, so it rounds them. `parity/repair.sh` asks for a result that is valid for GEOS and covers the same area, within 1e-11 of the
largest coordinate. [known.md](known.md#repair) has the differences.

## Limits

- 2D only. No Z, M, SRID or curves. WKB supports both byte orders.
- No intersection, union or buffer. Use `repair` or `convex_hull` to construct a new geometry.
- Blood is pre-alpha. This project works with version 0.0.30, and another version can break it.
