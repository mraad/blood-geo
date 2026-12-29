#!/usr/bin/env python3
"""Judges orientation, ring direction and the meeting of two segments with exact integers.

    signs.py CASES OURS GEOS     files of `primitives gen`, `smoke primitives` and `primitives run`

It judges each case where OURS and GEOS differ, and one in 50 of the others. A rounded crossing point has to be that of GEOS if both find a crossing.
With a NaN or an infinity, an answer from finite points has to be exact, and any other one has to be that of GEOS. Exits non-zero if OURS is wrong.
"""
import math
import struct
import sys

SAMPLE = 50


def whole(v):
    """In units of 2^-1074, so each double is a whole number."""
    n, d = v.as_integer_ratio()
    return n * ((1 << 1074) // d)


def sign(v):
    return (v > 0) - (v < 0)


def turn(a, b, c):
    """None if a number isn't finite."""
    if not all(map(math.isfinite, a + b + c)):
        return None
    a, b, c = (tuple(whole(v) for v in p) for p in (a, b, c))
    return sign((b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0]))


def same(a, b):
    """Not `a == b`: for a tuple, Python says that a NaN equals itself."""
    return a[0] == b[0] and a[1] == b[1]


def is_ccw(ring):
    """`Orientation.isCCW` of JTS: the turn at the highest point. None if that isn't finite."""
    n = len(ring) - 1
    high, low, at = ring[0], None, 0
    for i in range(1, n + 1):
        if ring[i][1] > ring[i - 1][1] and ring[i][1] >= high[1]:
            high, low, at = ring[i], ring[i - 1], i
    if at == 0:
        return False
    down = (at + 1) % n
    while down != at and ring[down][1] == high[1]:
        down = (down + 1) % n
    after, end = ring[down], ring[down - 1 if down > 0 else n - 1]
    if not same(end, high):
        return end[0] < high[0]
    return not (same(low, high) or same(after, high) or same(low, after)) and turn(low, high, after)


def on(p, a, b):
    return turn(a, b, p) == 0 and all(min(a[i], b[i]) <= p[i] <= max(a[i], b[i]) for i in (0, 1))


def meeting(p, q, r, s):
    """The kind (0 apart, 1 touch, 2 crossing, 3 common part) and the shared ends."""
    ends = {v for v in (p, q) if on(v, r, s)} | {v for v in (r, s) if on(v, p, q)}
    if ends:
        return (3 if len(ends) > 1 else 1), ends
    is_crossing = turn(p, q, r) * turn(p, q, s) < 0 and turn(r, s, p) * turn(r, s, q) < 0
    return (2 if is_crossing else 0), ends


def is_right(case, have, geos):
    v = struct.unpack("<8d", case)
    p = list(zip(v[::2], v[1::2]))
    side, ccw, kind = struct.unpack_from("<qQQ", have)
    turned, top = turn(*p[:3]), is_ccw(p + p[:1])
    if turned is None and have[:8] != geos[:8] or turned is not None and side != turned:
        return False
    if top is None and have[8:16] != geos[8:16] or top is not None and ccw != (top > 0):
        return False
    if not all(map(math.isfinite, v)):
        return have[16:] == geos[16:]
    want, ends = meeting(*p)
    if kind == 2 == want:
        return struct.unpack_from("<Q", geos, 16)[0] != 2 or have[16:] == geos[16:]
    # A segment without a length has its one point as a common part.
    if kind != want and not (kind == 3 and want == 1 and (p[0] == p[1] or p[2] == p[3])):
        return False
    got = struct.unpack_from("<4d", have, 24)
    return {got[i:i + 2] for i in range(0, (0, 2, 0, 4)[kind], 2)} == ends


def main(cases, ours, geos):
    data = [open(name, "rb").read() for name in (cases, ours, geos)]
    if not len(data[0]) == len(data[1]) == len(data[2]) > 0 or len(data[0]) % 64:
        sys.exit("the files don't have the same number of cases")
    rounded = judged = wrong = 0
    for at in range(0, len(data[0]), 64):
        case, have, want = (d[at:at + 64] for d in data)
        if have != want or at // 64 % SAMPLE == 0:
            judged += 1
            rounded += have != want
            if not is_right(case, have, want):
                wrong += 1
                if wrong < 4:
                    print("wrong", struct.unpack("<8d", case), have.hex(" ", 8), want.hex(" ", 8))
    print(f"signs: {len(data[0]) // 64} cases, {judged} judged, {rounded} not as in GEOS, {wrong} wrong")
    return wrong > 0


if __name__ == "__main__":
    sys.exit(main(*sys.argv[1:]))
