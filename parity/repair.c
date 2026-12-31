// Compares the repairs of `parity repair` with GEOS 3.15.1: GEOSMakeValid, method "structure".
//
//   repair CASES OURS   counts, and a line for each of the first mismatches; the exit status is 1 if there is one
//
// CASES is the input of `parity repair` and OURS its output, both 64-bit little-endian words. A case is a count and two
// geometries. A geometry is its type number in the C API and a count, then its members, or its runs of coordinates: a count, and
// x and y for each vertex. An answer is a code, and then a geometry if the code is 0.
//
// A valid geometry has to come back unchanged. For any other, GEOS has to find the repair valid, with the same members, points and
// lines as in its own repair, and the same areas but for rounding: GEOS cuts and joins edges in another order. So a thin part can be
// there or not, and an area can be in one polygon or two. GEOS also loses parts of some areas: then winding numbers decide.
#include <geos_c.h>
#include <math.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

enum { OK, OUT_OF_RANGE, UNSETTLED, UNREAD };

typedef struct { const uint64_t *at, *end; } Words;

static void quiet(const char *f, ...) {}

static void fail(const char *why) { fprintf(stderr, "repair: %s\n", why); exit(3); }

static Words load(const char *path) {
    FILE *f = fopen(path, "rb");
    if (!f || fseek(f, 0, SEEK_END)) fail("cannot open a file");
    long n = ftell(f);
    rewind(f);
    uint64_t *w = malloc(n + 8);
    if (n % 8 || fread(w, 1, n, f) != (size_t)n) fail("cannot read a file");
    fclose(f);
    return (Words){w, w + n / 8};
}

static uint64_t next(Words *w) {
    if (w->at == w->end) fail("a file ends too early");
    return *w->at++;
}

/// Always reads the whole geometry. NULL if GEOS refuses it.
static GEOSGeometry *read_geometry(Words *w) {
    uint64_t kind = next(w), n = next(w), made = 0;
    if (kind > GEOS_GEOMETRYCOLLECTION || n > (uint64_t)(w->end - w->at)) fail("not a geometry");
    GEOSGeometry **parts = calloc(n + 1, sizeof *parts), *out = NULL;
    for (uint64_t i = 0; i < n; i++) {
        if (kind > GEOS_POLYGON) parts[made] = read_geometry(w);
        else {
            uint64_t count = next(w);
            if (count > (uint64_t)(w->end - w->at) / 2) fail("a run is cut short");
            GEOSCoordSequence *s = GEOSCoordSeq_create(count, 2);
            for (uint64_t k = 0; k < count; k++) {
                double v[2];
                memcpy(v, w->at, 16);
                w->at += 2;
                GEOSCoordSeq_setXY(s, k, v[0], v[1]);
            }
            parts[made] = kind == GEOS_POINT ? GEOSGeom_createPoint(s) : kind == GEOS_LINESTRING ? GEOSGeom_createLineString(s) : GEOSGeom_createLinearRing(s);
        }
        if (parts[made]) made++;
    }
    if (made < n) return NULL;
    if (kind > GEOS_POLYGON) out = GEOSGeom_createCollection(kind, parts, n);
    else if (kind < GEOS_POLYGON) out = n ? parts[0] : kind == GEOS_POINT ? GEOSGeom_createEmptyPoint() : GEOSGeom_createEmptyLineString();
    else out = n ? GEOSGeom_createPolygon(parts[0], parts + 1, n - 1) : GEOSGeom_createEmptyPolygon();
    free(parts);
    return out;
}

static double worst;   // the widest difference that counts as rounding
static long spikes;    // areas that depend on a hole that touches its shell only at the end of a spike, or almost
static long geos_off;  // areas where GEOS is wrong by the definition
static GEOSMakeValidParams *params;
static long lines;     // repairs of GEOS with a line left over from an area

/// The largest coordinate of `g` without its sign.
static double reach(const GEOSGeometry *g) {
    double a, b, c, d;
    GEOSGeom_getExtent(g, &a, &b, &c, &d);
    return fmax(fmax(fabs(a), fabs(b)), fmax(fabs(c), fabs(d)));
}

/// How often a ring winds around a point. A ring that starts with a point that isn't finite covers nothing in GEOS.
static int winding(const GEOSGeometry *ring, double x, double y) {
    const GEOSCoordSequence *s = GEOSGeom_getCoordSeq(ring);
    unsigned n = 0;
    int turns = 0;
    double ax = NAN, ay = NAN, bx, by;
    GEOSCoordSeq_getSize(s, &n);
    for (unsigned i = 0; i < n; i++) {
        GEOSCoordSeq_getXY(s, i, &bx, &by);
        if (!isfinite(bx) || !isfinite(by)) {
            if (i == 0) return 0;
            continue;
        }
        double side = (bx - ax) * (y - ay) - (x - ax) * (by - ay);
        if (ay <= y && by > y && side > 0) turns++;
        if (ay > y && by <= y && side < 0) turns--;
        ax = bx, ay = by;
    }
    return turns;
}

static GEOSGeometry *filled(const GEOSGeometry *ring) {
    GEOSGeometry *p = GEOSGeom_createPolygon(GEOSGeom_clone(ring), NULL, 0), *fixed = GEOSMakeValidWithParams(p, params);
    GEOSGeom_destroy(p);
    return fixed;
}

/// At a unique leftmost vertex only its two incident edges reach that far.
/// If they leave in different directions, a wedge next to the vertex has nonzero winding.
static int has_left_corner(const GEOSGeometry *ring) {
    const GEOSCoordSequence *s = GEOSGeom_getCoordSeq(ring);
    unsigned n, left = 0;
    double x = INFINITY, y = 0, ax, ay, bx, by;
    int unique = 0;
    if (!GEOSCoordSeq_getSize(s, &n) || n < 4) return 0;
    for (unsigned i = 0; i < n - 1; i++) {
        if (!GEOSCoordSeq_getXY(s, i, &ax, &ay) || !isfinite(ax) || !isfinite(ay)) return 0;
        if (ax < x) x = ax, y = ay, left = i, unique = 1;
        else if (ax == x) unique = 0;
    }
    if (!unique || !GEOSCoordSeq_getXY(s, left ? left - 1 : n - 2, &ax, &ay)
                || !GEOSCoordSeq_getXY(s, left + 1, &bx, &by)) return 0;
    int turn = GEOSOrientationIndex(ax, ay, x, y, bx, by);
    return turn == 1 || turn == -1;
}

/// For a ring that GEOS calls empty: it loses some that have an area, for example A B A O B A.
static int has_area(const GEOSGeometry *ring) {
    double size = 0, edge = 0;
    GEOSGeometry *p = GEOSGeom_createPolygon(GEOSGeom_clone(ring), NULL, 0);
    int has = p && GEOSArea(p, &size) && GEOSLength(ring, &edge) && size > 1e-11 * reach(ring) * edge;
    GEOSGeom_destroy(p);
    return has || has_left_corner(ring);
}

/// Whether the common part of two areas is no wider than the rounding.
static int is_thin(const GEOSGeometry *a, const GEOSGeometry *b) {
    double size = 0, edge = 0;
    GEOSGeometry *both = GEOSIntersection(a, b);
    int thin = both && GEOSArea(both, &size) && GEOSLength(both, &edge) && size <= 1e-11 * reach(a) * edge;
    GEOSGeom_destroy(both);
    return thin;
}

/// The distance of two rings without their points that aren't finite: with one of these, GEOS has no distance. -1 if there is none.
static double distance(const GEOSGeometry *a, const GEOSGeometry *b) {
    const GEOSGeometry *rings[2] = {a, b};
    GEOSGeometry *lines[2] = {NULL, NULL};
    for (int k = 0; k < 2; k++) {
        const GEOSCoordSequence *s = GEOSGeom_getCoordSeq(rings[k]);
        unsigned n = 0, m = 0;
        GEOSCoordSeq_getSize(s, &n);
        double (*v)[2] = malloc((n + 1) * sizeof *v);
        for (unsigned i = 0; i < n; i++) {
            GEOSCoordSeq_getXY(s, i, &v[m][0], &v[m][1]);
            if (isfinite(v[m][0]) && isfinite(v[m][1])) m++;
        }
        if (m > 1) lines[k] = GEOSGeom_createLineString(GEOSCoordSeq_copyFromBuffer(v[0], m, 0, 0));
        free(v);
    }
    double apart = -1;
    if (!lines[0] || !lines[1] || !GEOSDistance(lines[0], lines[1], &apart)) apart = -1;
    for (int k = 0; k < 2; k++) if (lines[k]) GEOSGeom_destroy(lines[k]);
    return apart;
}

static int on_spike;   // `is_covered` depends on a spike

/// Whether a repair of `g` has to cover the point: the shell winds around it and no hole does, or a hole outside the shell does.
/// The rounding decides whether a hole is outside, if it meets the shell only where one of them has no width.
static int is_covered(const GEOSGeometry *g, double x, double y) {
    if (GEOSGeomTypeId(g) == GEOS_MULTIPOLYGON) {
        for (int i = 0; i < GEOSGetNumGeometries(g); i++) if (is_covered(GEOSGetGeometryN(g, i), x, y)) return 1;
        return 0;
    }
    if (GEOSisEmpty(g)) return 0;
    const GEOSGeometry *shell = GEOSGetExteriorRing(g);
    int in = winding(shell, x, y) != 0, extra = 0;
    for (int i = 0; i < GEOSGetNumInteriorRings(g); i++) {
        const GEOSGeometry *hole = GEOSGetInteriorRingN(g, i);
        if (!winding(hole, x, y)) continue;
        if (in) { in = 0; continue; }
        GEOSGeometry *a = filled(shell), *b = filled(hole);
        int met = a && b && !GEOSisEmpty(a) ? GEOSIntersects(a, b) : has_area(shell) ? GEOSIntersects(shell, hole) : 1;
        if (met == 0) extra = 1;
        double apart = distance(shell, hole);
        if (apart >= 0 && apart <= 1e-11 * reach(shell) && (met == 0 || is_thin(a, b))) on_spike = 1;
        GEOSGeom_destroy(a);
        GEOSGeom_destroy(b);
    }
    return in || extra;
}

/// Whether `got` covers the right ones of 5,000 points. For a repair of GEOS that is itself too damaged to compare.
static int has_right_points(const GEOSGeometry *in, const GEOSGeometry *got, double limit) {
    double x0, y0, x1, y1, off;
    GEOSGeom_getExtent(got, &x0, &y0, &x1, &y1);
    GEOSGeometry *edges = GEOSBoundary(got);
    int right = 1;
    for (int i = 1; i <= 5000 && right; i++) {
        double x = x0 + (x1 - x0) * fmod(i * 0.7548776662466927, 1), y = y0 + (y1 - y0) * fmod(i * 0.5698402909980532, 1);
        GEOSGeometry *p = GEOSGeom_createPointFromXY(x, y);
        if (GEOSDistance(p, edges, &off) && off > limit) right = is_covered(in, x, y) == (GEOSIntersects(got, p) == 1);
        GEOSGeom_destroy(p);
    }
    GEOSGeom_destroy(edges);
    return right;
}

/// Two areas are the same if they differ by a band along the edges that is at most 1e-11 of the largest coordinate wide.
/// If they differ more, the definition decides, in the middle of each part of the difference.
static const char *area_difference(const GEOSGeometry *in, GEOSGeometry *want, GEOSGeometry *got) {
    if (GEOSGeomTypeId(want) == GEOS_GEOMETRYCOLLECTION) lines++;
    if (GEOSEquals(want, got) == 1) return NULL;
    double off = 0, a = 0, b = 0;
    GEOSGeometry *d = GEOSSymDifference(want, got);
    double limit = 1e-11 * fmax(reach(want), reach(got));
    if (!d) return has_right_points(in, got, limit) ? geos_off++, NULL : "another area";
    if (!GEOSArea(d, &off) || !GEOSLength(want, &a) || !GEOSLength(got, &b)) return "GEOS can't measure them";
    double width = off / (a + b);
    const char *why = NULL;
    if (width <= limit) worst = fmax(worst, width / limit * 1e-11);
    else {
        int spiked = 0;
        for (int i = 0; i < GEOSGetNumGeometries(d) && !why; i++) {
            const GEOSGeometry *part = GEOSGetGeometryN(d, i);
            double size, edge, width, x, y;
            if (!GEOSArea(part, &size) || !GEOSLength(part, &edge) || size <= limit * edge) continue;
            // From the middle of the widest place to the edge. A narrow part is rounding.
            GEOSGeometry *radius = GEOSMaximumInscribedCircle(part, size / edge / 2), *p = radius ? GEOSGeomGetStartPoint(radius) : NULL;
            if (!p || !GEOSLength(radius, &width) || GEOSGeomGetX(p, &x) != 1 || GEOSGeomGetY(p, &y) != 1) why = "no point in a part";
            else if (width > limit) {
                on_spike = 0;
                if (is_covered(in, x, y) != (GEOSIntersects(got, p) == 1)) {
                    if (on_spike) spiked = 1;
                    else why = "another area";
                }
            }
            GEOSGeom_destroy(radius);
            GEOSGeom_destroy(p);
        }
        if (spiked) spikes++;
        else if (!why) geos_off++;
    }
    GEOSGeom_destroy(d);
    return why;
}

/// True if a coordinate is not 0 and below 1e-50 or above 1e50. GEOS can then call a valid geometry invalid. exact.py judges the validity.
static int find_extreme(double *x, double *y, void *found) {
    double v[2] = {fabs(*x), fabs(*y)};
    for (int i = 0; i < 2; i++) if (isfinite(v[i]) && (v[i] > 1e50 || (v[i] != 0 && v[i] < 1e-50))) *(int *)found = 1;
    return 1;
}
static int is_extreme(const GEOSGeometry *g) {
    int found = 0;
    GEOSGeom_destroy(GEOSGeom_transformXY(g, find_extreme, &found));
    return found;
}

/// `in` is the geometry before the repair.
static const char *difference(const GEOSGeometry *in, GEOSGeometry *want, GEOSGeometry *got) {
    int kind = GEOSGeomTypeId(in);
    if (kind == GEOS_POLYGON || kind == GEOS_MULTIPOLYGON) return area_difference(in, want, got);
    if (GEOSGeomTypeId(want) != GEOSGeomTypeId(got)) return "another type";
    if (kind != GEOS_GEOMETRYCOLLECTION) return GEOSEqualsIdentical(want, got) == 1 ? NULL : "other points";
    if (GEOSGetNumGeometries(want) != GEOSGetNumGeometries(got)) return "another number of members";
    for (int i = 0; i < GEOSGetNumGeometries(want); i++) {
        const char *why = difference(GEOSGetGeometryN(in, i), (GEOSGeometry *)GEOSGetGeometryN(want, i), (GEOSGeometry *)GEOSGetGeometryN(got, i));
        if (why) return why;
    }
    return NULL;
}

static void show(const char *name, const GEOSGeometry *g) {
    GEOSWKTWriter *w = GEOSWKTWriter_create();
    char *text = g ? GEOSWKTWriter_write(w, g) : NULL;
    printf("  %s %.500s\n", name, text ? text : "(none)");
}

int main(int argc, char **argv) {
    if (argc != 3) fail("usage: repair CASES OURS");
    initGEOS(quiet, quiet);
    Words cases = load(argv[1]), ours = load(argv[2]);
    params = GEOSMakeValidParams_create();
    GEOSMakeValidParams_setMethod(params, GEOS_MAKE_VALID_STRUCTURE);
    long shapes = 0, valid = 0, repaired = 0, refused[UNREAD + 1] = {0}, no_answer = 0, extreme = 0, bad = 0;
    while (cases.at < cases.end) {
        next(&cases);
        for (int k = 0; k < 2; k++, shapes++) {
            GEOSGeometry *g = read_geometry(&cases), *got = NULL, *want = NULL;
            uint64_t code = next(&ours);
            const char *why = NULL;
            if (code == OK) got = read_geometry(&ours);
            if (code > UNREAD) fail("not an answer");
            if ((code == UNREAD) != !g) why = "only one can read it";
            else if (code == UNSETTLED) { refused[code]++; why = "unexpected Unsettled"; }
            else if (code == OUT_OF_RANGE && !is_extreme(g)) why = "unexpected OutOfRange";
            else if (code != OK) refused[code]++;
            else if (!got) why = "GEOS can't read the repair";
            else if (GEOSisValid(g) == 1) valid++, why = GEOSEqualsIdentical(g, got) == 1 ? NULL : "a valid geometry has changed";
            else if (is_extreme(g) && GEOSEqualsIdentical(g, got) == 1) extreme++;
            else if (GEOSisValid(got) != 1) why = "the repair isn't valid";
            else if (!(want = GEOSMakeValidWithParams(g, params))) no_answer++;
            else repaired++, why = difference(g, want, got);
            if (why && bad++ < 5) {
                printf("mismatch %ld %c: %s\n", shapes / 2, "AB"[k], why);
                show("input", g);
                show("GEOS ", want);
                show("ours ", got);
            }
            GEOSGeom_destroy(g);
            GEOSGeom_destroy(got);
            GEOSGeom_destroy(want);
        }
    }
    if (ours.at != ours.end) fail("too many answers");
    printf("repair %ld shapes: %ld valid, %ld repaired, %ld without an answer of GEOS, %ld OutOfRange, %ld Unsettled, "
           "%ld unread, %ld mismatch, %ld areas where GEOS is wrong, %ld holes on a spike, %ld with a line, %ld extreme and valid, widest difference %.1e\n",
           shapes, valid, repaired, no_answer, refused[OUT_OF_RANGE], refused[UNSETTLED], refused[UNREAD], bad, geos_off, spikes, lines, extreme, worst);
    return bad > 0;
}
