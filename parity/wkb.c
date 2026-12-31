// The GEOS side of the WKB parity test. Only test programs link GEOS.
//
//   wkb suite [be] < cases.txt                    A and B of each line (name TAB A TAB B, as WKT or hex WKB) -> records
//   wkb damage SEED FROM COUNT < records     random damage to small records -> records
//   wkb compare ANSWERS [planted] < records  a line for each mismatch, then counts
//
// A record is a 4-byte length and WKB. An answer is 64-bit words: an error code or 0, the number of
// words that follow, and then for each geometry in document order: type number, index of the container
// plus 1 or 0, empty or not, envelope, and the number of members or rings. Each ring has its number of
// vertices, its envelope, and x and y. A NaN has one bit pattern, since processors disagree about it.
#include <geos_c.h>
#include <math.h>
#include <stdbool.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

enum { NOT_SUPPORTED = 1, BAD_LENGTH = 2, TOO_DEEP = 3 };

static GEOSContextHandle_t ctx;

_Noreturn static void fail(const char *why) {
	fprintf(stderr, "wkb: %s\n", why);
	exit(3);
}

static void quiet(const char *message, void *data) { (void)message, (void)data; }

typedef struct { uint64_t *at; size_t n, cap; } Words;

static void push(Words *w, uint64_t v) {
	if (w->n == w->cap) {
		w->cap = w->cap ? 2 * w->cap : 256;
		if (!(w->at = realloc(w->at, w->cap * 8))) fail("out of memory");
	}
	w->at[w->n++] = v;
}

static void push_f64(Words *w, double v) {
	uint64_t bits = 0x7FF8000000000000u;
	if (!isnan(v)) memcpy(&bits, &v, 8);
	push(w, bits);
}

static void push_envelope(Words *w, const GEOSGeometry *g) {
	double x0 = NAN, y0 = NAN, x1 = NAN, y1 = NAN;
	if (!GEOSisEmpty_r(ctx, g) && !(GEOSGeom_getXMin_r(ctx, g, &x0) && GEOSGeom_getYMin_r(ctx, g, &y0) &&
	                                GEOSGeom_getXMax_r(ctx, g, &x1) && GEOSGeom_getYMax_r(ctx, g, &y1)))
		fail("no envelope");
	push_f64(w, x0), push_f64(w, y0), push_f64(w, x1), push_f64(w, y1);
}

static void push_ring(Words *w, const GEOSGeometry *g) {
	const GEOSCoordSequence *cs = GEOSGeom_getCoordSeq_r(ctx, g);
	unsigned n;
	if (!cs || !GEOSCoordSeq_getSize_r(ctx, cs, &n)) fail("no coordinates");
	push(w, n);
	push_envelope(w, g);
	for (unsigned i = 0; i < n; i++) {
		double x, y;
		GEOSCoordSeq_getXY_r(ctx, cs, i, &x, &y);
		push_f64(w, x), push_f64(w, y);
	}
}

static void describe(Words *w, const GEOSGeometry *g, uint64_t parent, uint64_t *count) {
	int kind = GEOSGeomTypeId_r(ctx, g);
	uint64_t me = ++*count;
	push(w, (uint64_t)kind), push(w, parent), push(w, GEOSisEmpty_r(ctx, g) == 1);
	push_envelope(w, g);
	if (kind < GEOS_POLYGON) {
		push(w, 1);
		push_ring(w, g);
	} else if (kind == GEOS_POLYGON) {
		int holes = GEOSGetNumInteriorRings_r(ctx, g);
		push(w, (uint64_t)holes + 1);
		push_ring(w, GEOSGetExteriorRing_r(ctx, g));
		for (int i = 0; i < holes; i++) push_ring(w, GEOSGetInteriorRingN_r(ctx, g, i));
	} else {
		int n = GEOSGetNumGeometries_r(ctx, g);
		push(w, (uint64_t)n);
		for (int i = 0; i < n; i++) describe(w, GEOSGetGeometryN_r(ctx, g, i), me, count);
	}
}

static bool read_record(FILE *f, unsigned char **b, uint32_t *n) {
	size_t got = fread(n, 1, 4, f);
	if (got == 0) return false;
	if (got != 4 || !(*b = realloc(*b, *n + 64u)) || fread(*b, 1, *n, f) != *n) fail("a record is cut short");
	return true;
}

static void write_record(const unsigned char *b, uint32_t n) {
	if (fwrite(&n, 4, 1, stdout) != 1 || fwrite(b, 1, n, stdout) != n) fail("cannot write");
}

static uint64_t state;
static uint64_t rnd(void) {  // splitmix64
	uint64_t z = state += 0x9E3779B97F4A7C15u;
	z = (z ^ z >> 30) * 0xBF58476D1CE4E5B9u;
	z = (z ^ z >> 27) * 0x94D049BB133111EBu;
	return z ^ z >> 31;
}
static uint32_t pick(uint32_t n) { return (uint32_t)(rnd() % n); }

static uint32_t damage(unsigned char *b, uint32_t n) {
	static const double odd[] = {NAN, INFINITY, -INFINITY, 0.0, -0.0, 1e300};
	for (uint32_t k = pick(4); k-- > 0 && n > 8;) {
		uint32_t at = pick(pick(2) ? n : n < 24 ? n : 24);
		switch (pick(7)) {
		case 0: b[at] ^= (unsigned char)(1u << pick(8)); break;
		case 1: b[at] = (unsigned char)pick(9); break;
		case 2: n = at; break;
		case 3: memmove(b + at + 1, b + at, n - at); b[at] = (unsigned char)pick(256); n++; break;
		case 4: memmove(b + at, b + at + 1, n - at - 1); n--; break;
		default:  // a coordinate of a geometry without members or a polygon: the first ones are here
			at = 5 + (b[1] > 1 ? 4 : 0) + (b[1] == 3 ? 4 : 0) + 8 * pick(12);
			if (at + 8 <= n) memcpy(b + at, &odd[pick(6)], 8);
		}
	}
	return n;
}

int main(int argc, char **argv) {
	if (strncmp(GEOSversion(), "3.15.1-", 7)) fail("needs GEOS 3.15.1");
	ctx = GEOS_init_r();
	GEOSContext_setErrorMessageHandler_r(ctx, quiet, NULL);
	const char *mode = argc > 1 ? argv[1] : "";
	unsigned char *b = NULL;
	uint32_t n;
	if (!strcmp(mode, "suite") && (argc == 2 || (argc == 3 && !strcmp(argv[2], "be")))) {
		char *line = NULL;
		size_t cap = 0;
		unsigned long refused = 0, written = 0;
		while (getline(&line, &cap, stdin) > 0) {
			if (line[0] == '#') continue;
			line[strcspn(line, "\r\n")] = 0;
			char *rest = line;
			strsep(&rest, "\t");
			for (int k = 0; k < 2 && rest; k++) {
				const char *wkt = strsep(&rest, "\t");
				size_t hex = strspn(wkt, "0123456789ABCDEFabcdef");
				GEOSGeometry *g = hex > 8 && !wkt[hex] ? GEOSGeomFromHEX_buf_r(ctx, (const unsigned char *)wkt, hex)
				                                       : GEOSGeomFromWKT_r(ctx, wkt);
				size_t size = 0;
				unsigned char *w = NULL;
				if (g) {
					GEOSWKBWriter *to = GEOSWKBWriter_create_r(ctx);
					GEOSWKBWriter_setOutputDimension_r(ctx, to, 2);
					GEOSWKBWriter_setByteOrder_r(ctx, to, argc == 3 ? GEOS_WKB_XDR : GEOS_WKB_NDR);
					w = GEOSWKBWriter_write_r(ctx, to, g, &size);
					GEOSWKBWriter_destroy_r(ctx, to);
				}
				if (w) write_record(w, (uint32_t)size), written++;
				else refused++, fprintf(stderr, "suite: GEOS refuses %s: %.70s\n", line, wkt);
				GEOSFree_r(ctx, w);
				if (g) GEOSGeom_destroy_r(ctx, g);
			}
		}
		fprintf(stderr, "suite: %lu geometries, and %lu that GEOS refuses\n", written, refused);
		return written ? 0 : 1;
	}
	if (!strcmp(mode, "damage") && argc == 5) {
		struct { unsigned char *b; uint32_t n; } *small = NULL;
		size_t count = 0;
		while (read_record(stdin, &b, &n)) {
			if (n > 400) continue;
			if (!(small = realloc(small, (count + 1) * sizeof *small)) || !(small[count].b = malloc(n))) fail("out of memory");
			memcpy(small[count].b, b, n), small[count++].n = n;
		}
		if (!count) fail("no small records");
		uint64_t seed = strtoull(argv[2], NULL, 10), from = strtoull(argv[3], NULL, 10), end = from + strtoull(argv[4], NULL, 10);
		unsigned char copy[464];
		for (uint64_t k = from; k < end; k++) {
			state = seed * 0xD1342543DE82EF95u ^ k * 0x2545F4914F6CDD1Du;
			size_t i = rnd() % count;
			memcpy(copy, small[i].b, small[i].n);
			write_record(copy, damage(copy, small[i].n));
		}
		return 0;
	}
	if (strcmp(mode, "compare") || argc < 3) fail("usage: suite | damage SEED FROM COUNT | compare ANSWERS [planted]");
	FILE *answers = fopen(argv[2], "rb");
	if (!answers) fail("cannot open the answers");
	bool planted = argc > 3;
	unsigned long same = 0, both_refuse = 0, only_ours[8] = {0}, bad = 0, total = 0;
	Words want = {0}, got = {0};
	while (read_record(stdin, &b, &n)) {
		uint64_t head[2];
		if (fread(head, 8, 2, answers) != 2 || head[0] > 7) fail("no answer: the program stopped early");
		got.n = 0;
		for (uint64_t i = 0; i < head[1]; i++) push(&got, 0);
		if (fread(got.at, 8, got.n, answers) != got.n) fail("an answer is cut short");
		if (planted && total == 1000 && got.n > 7) got.at[7] ^= 1;
		total++;
		GEOSGeometry *g = GEOSGeomFromWKB_buf_r(ctx, b, n);
		want.n = 0;
		uint64_t count = 0;
		if (g && head[0] == 0) describe(&want, g, 0, &count);
		const char *why = NULL;
		if (!g && head[0] == 0) why = "GEOS refuses it";
		else if (!g) both_refuse++;
		else if (head[0] == 0) {
			if (want.n == got.n && !memcmp(want.at, got.at, 8 * want.n)) same++;
			else why = "another geometry";
		} else {
			// What GEOS reads and we don't: unsupported type codes, bytes after the end, and deep nesting.
			size_t size = 0;
			unsigned char *w = NULL;
			if (head[0] == BAD_LENGTH && (w = GEOSGeomToWKB_buf_r(ctx, g, &size)) && size >= n) why = "we want more bytes";
			else if (head[0] != NOT_SUPPORTED && head[0] != BAD_LENGTH && head[0] != TOO_DEEP) why = "only we refuse it";
			else only_ours[head[0]]++;
			GEOSFree_r(ctx, w);
		}
		if (why && bad++ < 10) {
			printf("MISMATCH %s: record %lu, our code %llu, ", why, total - 1, (unsigned long long)head[0]);
			for (uint32_t i = 0; i < n && i < 300; i++) printf("%02x", b[i]);
			puts("");
		}
		if (g) GEOSGeom_destroy_r(ctx, g);
	}
	if (fgetc(answers) != EOF) fail("too many answers");
	printf("records %lu  same %lu  both refuse %lu  only we refuse: type %lu, bytes after the end %lu, depth %lu  mismatches %lu\n",
	       total, same, both_refuse, only_ours[1], only_ours[2], only_ours[3], bad);
	return bad != 0 || total == 0;
}
