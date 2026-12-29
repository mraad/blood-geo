#!/usr/bin/env python3
"""The exact answers, from the definition of the DE-9IM and not from GEOS.

    exact.py test                                hand-made cases, and a planted error
    exact.py judge CASES PROGRAM...              answers of each `PROGRAM run` against the exact ones
    exact.py stated ORACLE < suite.txt           the answers that the GEOS and JTS test files state
    exact.py judge-valid CASES ANSWERS           the answers of `PROGRAM valid` against the exact ones
    exact.py valid CASES > ANSWERS               validity, for `oracle compare-valid ANSWERS < CASES`

Every finite double is a fraction, so nothing here rounds or overflows. All edges of both shapes are cut at all points
where they meet. Each piece, each end of a piece and each side of a piece is then in one part of A and one part of B.

The rules for a collection are those of JTS: its areas are one area, areas come before lines and lines before points, and
an end of a line is in the boundary if an odd number of line ends is there. Invalid and non-finite shapes have no exact answer.
CASES has the format of `oracle.c`. The time grows with the square of the number of edges, so MAX_EDGES limits it.
"""
import math
import os
import re
import struct
import subprocess
import sys
import tempfile
from collections import Counter, defaultdict
from concurrent.futures import ProcessPoolExecutor
from fractions import Fraction

POINT, LINE, LINEARRING, POLYGON, MULTIPOINT, MULTILINE, MULTIPOLYGON, COLLECTION = range(8)
KINDS = "POINT LINESTRING LINEARRING POLYGON MULTIPOINT MULTILINESTRING MULTIPOLYGON GEOMETRYCOLLECTION".split()
NAMES = "intersects disjoint equals touches crosses within contains overlaps covers coveredBy relate".split()
PATTERNS = ["T*F**F***", "FF*FF****", "T********", "0********", "212101212", "T*T***T**", "F***T****"]
NOPS, RELATE = 21, 10
MAX_EDGES = int(os.environ.get("MAX_EDGES", 300))
I, B, E = range(3)


class Shape:
    """The parts of a geometry. `groups` has the polygons of each MULTIPOLYGON, which may not overlap."""

    def __init__(self, geometry):
        self.points, self.lines, self.polygons, self.groups, self.bare_rings = [], [], [], [], []
        self.add(geometry)

    def add(self, geometry):
        kind, members = geometry
        if kind == POINT:
            self.points += members[0]
        elif kind in (LINE, LINEARRING):
            if members[0]:
                if kind == LINEARRING:
                    self.bare_rings.append(len(self.lines))
                self.lines.append(members[0])
        elif kind == POLYGON:
            if any(members):
                self.polygons.append(members)
        else:
            first = len(self.polygons)
            for m in members:
                self.add(m)
            if kind == MULTIPOLYGON:
                self.groups.append(range(first, len(self.polygons)))

    def runs(self):
        return [self.points, *self.lines, *(r for p in self.polygons for r in p)]

    def dimension(self):
        return 2 if self.polygons else 1 if self.lines else 0 if self.points else -1


def side(p, q, r):
    return (q[0] - p[0]) * (r[1] - p[1]) - (q[1] - p[1]) * (r[0] - p[0])


def in_box(p, q, r):
    return min(p[0], q[0]) <= r[0] <= max(p[0], q[0]) and min(p[1], q[1]) <= r[1] <= max(p[1], q[1])


def cut(s, t, on):
    """Adds the points where the segments s and t meet to both."""
    (p, q), (r, u) = s, t
    if max(p[0], q[0]) < min(r[0], u[0]) or max(r[0], u[0]) < min(p[0], q[0]) or \
       max(p[1], q[1]) < min(r[1], u[1]) or max(r[1], u[1]) < min(p[1], q[1]):
        return
    a, b, c, d = side(p, q, r), side(p, q, u), side(r, u, p), side(r, u, q)
    if (a > 0 and b < 0 or a < 0 and b > 0) and (c > 0 and d < 0 or c < 0 and d > 0):
        w = Fraction(c, c - d)
        x = (p[0] + w * (q[0] - p[0]), p[1] + w * (q[1] - p[1]))
        on[s].add(x)
        on[t].add(x)
        return
    for v, value in (r, a), (u, b):
        if value == 0 and in_box(p, q, v):
            on[s].add(v)
    for v, value in (p, c), (q, d):
        if value == 0 and in_box(r, u, v):
            on[t].add(v)


def pieces_of(run):
    """The segments of a run of vertices, without repeated vertices, each from its smaller end."""
    return [(min(p, q), max(p, q)) for p, q in zip(run, run[1:]) if p != q]


class Arrangement:
    def __init__(self, shapes):
        self.shapes = shapes
        chains = []  # (shape, "line" or "ring", polygon or line, ring), segments
        for g, s in enumerate(shapes):
            chains += [((g, "line", i, 0), pieces_of(line)) for i, line in enumerate(s.lines)]
            chains += [((g, "ring", i, j), pieces_of(r)) for i, p in enumerate(s.polygons) for j, r in enumerate(p)]
        on = {s: set(s) for _, segments in chains for s in segments}
        segments = list(on)
        for i, s in enumerate(segments):
            for t in segments[:i]:
                cut(s, t, on)
        for s in segments:
            for g in shapes:
                for v in g.points:
                    if in_box(*s, v) and side(*s, v) == 0:
                        on[s].add(v)
        split = {s: list(zip(sorted(v), sorted(v)[1:])) for s, v in on.items()}
        self.owners = defaultdict(Counter)  # piece -> how often each chain runs over it
        for name, segs in chains:
            for s in segs:
                for piece in split[s]:
                    self.owners[piece][name] += 1
        self.rings = [(name, segs) for name, segs in chains if name[1] == "ring"]
        self.sides = {e: self.inside(e) for e in self.owners}
        self.at = defaultdict(list)  # node -> pieces
        for e in self.owners:
            for v in e:
                self.at[v].append(e)

    def beyond(self, m, segments, k):
        """Is the number of segments beyond m odd, in direction y (k = 1) or x (k = 0)? Those through m don't count."""
        odd, j = False, 1 - k
        for p, q in segments:
            if (p[j] <= m[j]) != (q[j] <= m[j]):
                if p[j] > q[j]:
                    p, q = q, p
                s = side(p, q, m)
                odd ^= s < 0 if k else s > 0
        return odd

    def inside(self, piece):
        """For the two sides of a piece: the rings that have it inside."""
        (p, q), result = piece, (set(), set())
        m = (Fraction(p[0] + q[0]) / 2, Fraction(p[1] + q[1]) / 2)
        for name, segs in self.rings:
            far = self.beyond(m, segs, 0 if p[0] == q[0] else 1)
            near = far ^ (self.owners[piece][name] % 2 == 1)
            if far:
                result[0].add(name)
            if near:
                result[1].add(name)
        return result

    def in_polygon(self, rings, g, i):
        return sum(1 for r in rings if r[0] == g and r[2] == i) % 2 == 1

    def in_area(self, rings, g):
        return any(self.in_polygon(rings, g, i) for i in range(len(self.shapes[g].polygons)))

    # ---- Validity

    def is_simple(self, name):
        degree = Counter()
        for e, owners in self.owners.items():
            if owners[name] > 1:
                return False
            if owners[name]:
                degree.update(e)
        return len(degree) >= 3 and all(n == 2 for n in degree.values())

    def is_valid(self, g):
        shape = self.shapes[g]
        if any(len(set(line)) < 2 for line in shape.lines):
            return False
        for i in shape.bare_rings:
            if shape.lines[i][0] != shape.lines[i][-1] or not self.is_simple((g, "line", i, 0)):
                return False
        for i, polygon in enumerate(shape.polygons):
            if not polygon[0]:
                return False
            names = [(g, "ring", i, j) for j, r in enumerate(polygon) if r]
            if any(polygon[n[3]][0] != polygon[n[3]][-1] or not self.is_simple(n) for n in names):
                return False
            touching = defaultdict(set)
            for e, owners in self.owners.items():
                mine = [n for n in names if owners[n]]
                if len(mine) > 1:
                    return False
                if not mine:
                    continue
                for v in e:
                    touching[v].add(mine[0])
                around = (self.sides[e][0] & self.sides[e][1]) & set(names)
                if around != (set() if mine[0][3] == 0 else {names[0]}):
                    return False
            # The inside is in one piece if the rings and the points where they touch make no loop.
            parent = {n: n for n in names}

            def root(n):
                while parent[n] != n:
                    n = parent[n]
                return n

            for rings in touching.values():
                first, *others = rings
                for r in others:
                    a, b = root(first), root(r)
                    if a == b:
                        return False
                    parent[a] = b
        for group in shape.groups:
            for e, owners in self.owners.items():
                if sum(1 for n in owners if owners[n] and n[:2] == (g, "ring") and n[2] in group) > 1:
                    return False
                if any(sum(self.in_polygon(s, g, i) for i in group) > 1 for s in self.sides[e]):
                    return False
        return True

    # ---- The matrix

    def matrix(self):
        found = [[-1] * 3 for _ in range(3)]
        found[E][E] = 2

        def add(where, dimension):
            a, b = where
            found[a][b] = max(found[a][b], dimension)

        filled = {e: [[self.in_area(s, g) for s in self.sides[e]] for g in (0, 1)] for e in self.owners}
        on_line = {e: {n[0] for n in owners if owners[n] and n[1] == "line"} for e, owners in self.owners.items()}
        for e in self.owners:
            for k in (0, 1):
                add([I if filled[e][g][k] else E for g in (0, 1)], 2)
            add([I if all(filled[e][g]) else B if any(filled[e][g]) else I if g in on_line[e] else E for g in (0, 1)], 1)
        ends = [Counter(v for line in s.lines for v in (line[0], line[-1])) for s in self.shapes]
        points = [set(s.points) for s in self.shapes]
        for v in {*self.at, *points[0], *points[1]}:
            where = []
            for g in (0, 1):
                if v in self.at:
                    around = [x for e in self.at[v] for x in filled[e][g]]
                else:
                    around = [self.in_area({n for n, segs in self.rings if self.beyond(v, segs, 1)}, g)]
                where.append(I if all(around) else B if any(around) else
                             B if ends[g][v] % 2 else
                             I if any(g in on_line[e] for e in self.at.get(v, ())) or v in points[g] else E)
            add(where, 0)
        return "".join("F012"[d + 1] for row in found for d in row)


def fits(matrix, pattern):
    return all(p == "*" or (p == "T" and m != "F") or p == m for m, p in zip(matrix, pattern))


def answers(m, da, db):
    """The named predicates, from the matrix and the dimensions. OGC 06-103r4, with `covers` of JTS."""
    def any_of(*patterns):
        return any(fits(m, p) for p in patterns)
    intersects = not fits(m, "FF*FF****")
    contains, within = fits(m, "T*****FF*"), fits(m, "T*F**F***")
    crosses = fits(m, "T*T******") if da < db else fits(m, "T*****T**") if da > db else da == 1 and fits(m, "0********")
    overlaps = da == db and fits(m, "1*T***T**" if da == 1 else "T*T***T**")
    # Two empty shapes are equal sets, as the test files of JTS say, although the pattern needs a common point.
    equals = fits(m, "T*F**FFF*") or da == db == -1
    return [intersects, not intersects, equals, any_of("FT*******", "F**T*****", "F***T****"), crosses, within,
            contains, overlaps, any_of("T*****FF*", "*T****FF*", "***T**FF*", "****T*FF*"),
            any_of("T*F**F***", "*TF**F***", "**FT*F***", "**F*TF***"), m, *(fits(m, p) for p in PATTERNS)]


def exact(a, b):
    """(matrix, dimension of A, dimension of B), or why there is none."""
    shapes = Shape(a), Shape(b)
    runs = [r for s in shapes for r in s.runs()]
    if not all(math.isfinite(c) for r in runs for v in r for c in v):
        return "not finite"
    if sum(len(r) for r in runs) > MAX_EDGES:
        return "too large"
    # The same factor for all coordinates makes them integers, which are faster than fractions.
    factor = max((c.as_integer_ratio()[1] for r in runs for v in r for c in v), default=1)
    for r in runs:
        for i, (x, y) in enumerate(r):
            (n, d), (o, e) = x.as_integer_ratio(), y.as_integer_ratio()
            r[i] = (n * (factor // d), o * (factor // e))
    # `points` is a list of its own, so it is among the runs too.
    plan = Arrangement(shapes)
    if not (plan.is_valid(0) and plan.is_valid(1)):
        return "invalid"
    return plan.matrix(), shapes[0].dimension(), shapes[1].dimension()


# ---- Files

def read_cases(data):
    at = 0
    while at < len(data):
        n = struct.unpack_from("<Q", data, at)[0]
        yield data[at:at + 8 * (n + 1)]
        at += 8 * (n + 1)


def decode(case):
    at = 8

    def word():
        nonlocal at
        at += 8
        return struct.unpack_from("<Q", case, at - 8)[0]

    def ring():
        nonlocal at
        n = word()
        v = struct.unpack_from(f"<{2 * n}d", case, at)
        at += 16 * n
        return list(zip(v[::2], v[1::2]))

    def geometry():
        kind, n = word(), word()
        members = [ring() if kind <= POLYGON else geometry() for _ in range(n)]
        # An empty point or line can also be written without a ring.
        return kind, members or ([[]] if kind <= LINEARRING else [])
    return geometry(), geometry()


def parse(text):
    """WKT without EMPTY members of a point list, for the cases below."""
    tokens = re.findall(r"[A-Z]+|[(),]|[-+.\deE]+", text)

    def vertex():
        x = float(tokens.pop(0))
        return x, float(tokens.pop(0))

    def several(item):
        if tokens[0] == "EMPTY":
            tokens.pop(0)
            return []
        out = []
        while tokens.pop(0) in "(,":
            out.append(item())
        return out

    def geometry():
        kind = KINDS.index(tokens.pop(0))
        if kind <= LINEARRING:
            return kind, [several(vertex)]
        if kind == POLYGON:
            return kind, several(lambda: several(vertex))
        if kind == COLLECTION:
            return kind, several(geometry)
        return kind, several({MULTIPOINT: lambda: (POINT, [several(vertex)]), MULTILINE: lambda: (LINE, [several(vertex)]),
                              MULTIPOLYGON: lambda: (POLYGON, several(lambda: several(vertex)))}[kind])
    return geometry()


def ask(program, cases):
    """The 42 answers of a program for each case. A case that stops it has the answer 4 (crash) everywhere."""
    out, size = [], 4 * 2 * NOPS
    while len(out) < len(cases):
        done = subprocess.run([program, "run"], input=b"".join(cases[len(out):]), capture_output=True)
        n = len(done.stdout) // size
        out += [struct.unpack_from(f"<{2 * NOPS}I", done.stdout, i * size) for i in range(n)]
        if len(out) < len(cases):
            if done.returncode >= 0 and n == 0 and not done.stdout and b"Segmentation" not in done.stderr:
                sys.exit(f"{program}: exit {done.returncode}: {done.stderr[-300:]!r}")
            out.append((4,) * (2 * NOPS))
    return out


def text(answer):
    if answer == 15:
        return "not the same plain and prepared"
    if answer < 16:
        return ["false", "true", "error", "unsupported", "crash"][answer]
    return "".join("F012"[(answer - 16) >> (2 * i) & 3] for i in range(8, -1, -1))


def compare(got, truth):
    """The operations where a program is wrong: (name, direction, its answer, the exact one)."""
    m, da, db = truth
    turned = "".join(m[i] for i in (0, 3, 6, 1, 4, 7, 2, 5, 8))
    wrong = []
    for k, (matrix, x, y) in enumerate([(m, da, db), (turned, db, da)]):
        for op, want in enumerate(answers(matrix, x, y)):
            # The OGC standard doesn't define a named predicate for an empty shape. The matrix is defined.
            if min(da, db) < 0 and op < RELATE:
                continue
            have = got[k * NOPS + op]
            if text(have) != (want if op == RELATE else str(want).lower()):
                wrong.append(((NAMES + PATTERNS)[op], "BA" if k else "AB", text(have), want))
        # The last three patterns aren't valid: one is short, which is false if the shapes are apart, one has a bad symbol, and one has lower case.
        for name, have, allowed in zip(("short", "bad symbol", "lower case"), got[k * NOPS + RELATE + 1 + len(PATTERNS):(k + 1) * NOPS], ((0, 2), (2,), (0,))):
            if have not in allowed:
                wrong.append((name, "BA" if k else "AB", text(have), "an error" if 2 in allowed else "false"))
    return wrong


def judge_shard(work):
    programs, cases = work
    truth = [exact(*decode(c)) for c in cases]
    return truth, [ask(p, cases) for p in programs]


def judge(path, programs):
    cases = list(read_cases(open(path, "rb").read()))
    size = 250
    shards = [(programs, cases[i:i + size]) for i in range(0, len(cases), size)]
    skipped, judged, wrong, seen = Counter(), 0, [Counter() for _ in programs], [[] for _ in programs]
    with ProcessPoolExecutor(int(os.environ.get("JOBS", max(1, os.cpu_count() // 2)))) as pool:
        for shard, (truth, got) in enumerate(pool.map(judge_shard, shards)):
            for i, t in enumerate(truth):
                if isinstance(t, str):
                    skipped[t] += 1
                    continue
                judged += 1
                for k in range(len(programs)):
                    bad = compare(got[k][i], t)
                    if bad:
                        wrong[k]["pairs"] += 1
                        wrong[k].update({f"{name}" for name, *_ in bad})
                        seen[k].append((shard * size + i, bad))
    print(f"{judged} pairs judged, skipped: {dict(skipped)}")
    for program, w, s in zip(programs, wrong, seen):
        print(f"{program}: wrong in {w.pop('pairs', 0)} pairs {dict(w)}")
        for i, bad in s:
            print(f"  case {i}: " + "; ".join(f"{n} {d} {a}, exact {b}" for n, d, a, b in bad))
    return judged, seen


def stated(oracle):
    lines = [x.rstrip("\n").split("\t") for x in sys.stdin]
    done = subprocess.run([oracle, "read"], input="\n".join("\t".join(x) for x in lines).encode(), capture_output=True, check=True)
    status = [x.split("\t")[0] for x in done.stderr.decode().splitlines() if x.startswith(("case\t", "unread\t"))]
    if len(status) != len(lines):
        sys.exit("the oracle did not report each line")
    cases, checked, bad, skipped = read_cases(done.stdout), 0, 0, Counter()
    for state, line in zip(status, lines):
        if state != "case":
            continue
        case = next(cases)
        if len(line) < 4 or not line[3]:
            continue
        truth = exact(*decode(case))
        if isinstance(truth, str):
            skipped[truth] += 1
            continue
        m, da, db = truth
        for item in filter(None, line[3].split(";")):
            name, swapped, pattern, want = item.split()
            if swapped == "1":
                m2, x, y = "".join(m[i] for i in (0, 3, 6, 1, 4, 7, 2, 5, 8)), db, da
            else:
                m2, x, y = m, da, db
            have = fits(m2, pattern.upper()) if name == "relate" else answers(m2, x, y)[NAMES.index(name)]
            checked += 1
            if have != (want == "1"):
                bad += 1
                print(f"differs: {line[0]}: {item}, exact {m2}\n  {line[1][:300]}\n  {line[2][:300]}")
    print(f"stated answers: {checked} checked, {bad} differ, skipped pairs: {dict(skipped)}")


def valid(path):
    for case in read_cases(open(path, "rb").read()):
        for g in decode(case):
            result = exact(g, (POINT, [[]]))
            sys.stdout.buffer.write(struct.pack("<I", 2 if result in ("too large", "not finite") else result != "invalid"))


def judge_valid(path, answers):
    """A shape that isn't finite or has too many edges is left out."""
    shapes = [g for case in read_cases(open(path, "rb").read()) for g in decode(case)]
    got = memoryview(open(answers, "rb").read()).cast("I")
    if len(got) != len(shapes):
        sys.exit("another number of answers")
    count = wrong = 0
    for g, have in zip(shapes, got):
        result = exact(g, (POINT, [[]]))
        if result not in ("too large", "not finite"):
            count += 1
            wrong += have != (result != "invalid")
    print(f"validity {count} shapes, {wrong} wrong")


SQUARE = "POLYGON((0 0,4 0,4 4,0 4,0 0))"
TESTS = [
    ("POINT(1 1)", "POINT(1 1)", "0FFFFFFF2"),
    ("POINT(1 1)", "POINT EMPTY", "FF0FFFFF2"),
    ("POINT EMPTY", "POLYGON EMPTY", "FFFFFFFF2"),
    ("POINT(4 2)", SQUARE, "F0FFFF212"),
    ("POINT(2 2)", SQUARE, "0FFFFF212"),
    ("LINESTRING(0 0,4 4)", "LINESTRING(0 4,4 0)", "0F1FF0102"),
    ("LINESTRING(0 0,1 0,1 1,0 0)", "POINT(0 0)", "0F1FFFFF2"),  # a closed line has no boundary
    ("MULTILINESTRING((0 0,1 1),(1 1,2 0))", "POINT(1 1)", "0F1FF0FF2"),  # two ends at one point
    ("MULTILINESTRING((0 0,1 1),(1 1,2 0),(1 1,1 5))", "POINT(1 1)", "FF10F0FF2"),  # three
    ("LINESTRING(-1 2,5 2)", SQUARE, "101FF0212"),
    ("LINESTRING(0 0,4 0)", SQUARE, "F1FF0F212"),
    (SQUARE, SQUARE, "2FFF1FFF2"),
    (SQUARE, "POLYGON((4 0,8 0,8 4,4 4,4 0))", "FF2F11212"),
    (SQUARE, "POLYGON((4 4,8 4,8 8,4 8,4 4))", "FF2F01212"),
    (SQUARE, "POLYGON((2 2,6 2,6 6,2 6,2 2))", "212101212"),
    (SQUARE, "POLYGON((1 1,2 1,2 2,1 1))", "212FF1FF2"),
    ("POLYGON((0 0,9 0,9 9,0 9,0 0),(3 3,3 6,6 6,6 3,3 3))", "POINT(4 4)", "FF2FF10F2"),
    ("POLYGON((0 0,9 0,9 9,0 9,0 0),(3 3,3 6,6 6,6 3,3 3))", "POLYGON((3 3,6 3,6 6,3 6,3 3))", "FF2F112F2"),
    # Two squares of a collection with a common side are one area.
    (f"GEOMETRYCOLLECTION({SQUARE},POLYGON((4 0,8 0,8 4,4 4,4 0)))", "POINT(4 2)", "0F2FF1FF2"),
    (f"GEOMETRYCOLLECTION({SQUARE},POLYGON((4 0,8 0,8 4,4 4,4 0)))", "POLYGON((0 0,8 0,8 4,0 4,0 0))", "2FFF1FFF2"),
    (f"GEOMETRYCOLLECTION({SQUARE},LINESTRING(2 2,9 2))", "POINT(4 2)", "FF20F1FF2"),
    # Two units in the last place off the diagonal.
    ("LINESTRING(0 0,3 3)", "POINT(0.1 0.10000000000000003)", "FF1FF00F2"),
    ("LINESTRING(0 1e155,1e155 0)", "LINESTRING(0 0,1e155 1e155)", "0F1FF0102"),
    # GEOS is wrong here: issues 1594, 1596 and 1627.
    ("POINT EMPTY", "GEOMETRYCOLLECTION(LINESTRING EMPTY,POINT(1 1))", "FFFFFF0F2"),
    ("LINESTRING(0 0,5 5,10 0)", "GEOMETRYCOLLECTION(MULTIPOINT((0 0),(10 0)),LINESTRING(100 100,101 101))", "FF10FF102"),
    ("LINESTRING(6 1,2 0,3 2,5 0)", "LINESTRING(6 1,4 0.5,2 0,3 2,5 0)", "1FFF0FFF2"),
    ("POLYGON((0 0,4 4,4 0,0 4,0 0))", "POINT(1 1)", "invalid"),
    ("POLYGON((0 0,9 0,9 9,0 9,0 0),(0 0,5 2,2 5,0 0),(5 2,9 9,2 5,5 2))", "POINT(1 1)", "invalid"),  # inside cut in two
    ("POLYGON((0 0,9 0,9 9,0 9,0 0),(0 0,5 2,2 5,0 0))", "POINT(8 1)", "0F2FF1FF2"),
    ("MULTIPOLYGON(((0 0,4 0,4 4,0 4,0 0)),((4 0,8 0,8 4,4 4,4 0)))", "POINT(1 1)", "invalid"),
    ("MULTIPOLYGON(((0 0,4 0,4 4,0 4,0 0)),((1 1,2 1,2 2,1 1)))", "POINT(1 1)", "invalid"),
    ("MULTIPOLYGON(((0 0,4 0,4 4,0 4,0 0)),((4 4,8 4,8 8,4 4)))", "POINT(4 4)", "FF20F1FF2"),
    ("LINESTRING(1 1,1 1)", "POINT(1 1)", "invalid"),
]


def test():
    failed = 0
    for a, b, want in TESTS:
        got = exact(parse(a), parse(b))
        back = exact(parse(b), parse(a))
        if isinstance(got, tuple):
            turned = "".join(got[0][i] for i in (0, 3, 6, 1, 4, 7, 2, 5, 8))
            if back[0] != turned:
                failed += 1
                print(f"FAILED: {a} | {b}: {got[0]}, and swapped {back[0]}")
            got = got[0]
        if got != want:
            failed += 1
            print(f"FAILED: {a} | {b}: {got}, not {want}")
    # A right answer passes and a planted wrong one is found.
    truth = ("0F1FF0102", 1, 1)
    code = lambda x: 16 + sum("F012".index(c) << 2 * (8 - i) for i, c in enumerate(x)) if isinstance(x, str) else int(x)
    right = [code(x) for x in answers(*truth)] + [2, 2, 0]
    both = right + [code(x) for x in answers("0F1FF0102", 1, 1)] + [2, 2, 0]
    planted = both.copy()
    planted[3] ^= 1
    planted[19] = 0
    planted[NOPS] = 15
    if compare(both, truth) or [w[0] for w in compare(planted, truth)] != ["touches", "bad symbol", "intersects"]:
        failed += 1
        print("FAILED: the planted error")
    print(f"{len(TESTS)} cases, {failed} failed")
    return failed


if __name__ == "__main__":
    match sys.argv[1:]:
        case ["test"]:
            sys.exit(test() > 0)
        case ["judge", path, program, *more]:
            judge(path, [program, *more])
        case ["stated", oracle]:
            stated(oracle)
        case ["judge-valid", path, answers]:
            judge_valid(path, answers)
        case ["valid", path]:
            valid(path)
        case _:
            sys.exit(__doc__)
