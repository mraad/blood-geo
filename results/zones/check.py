"""Check every polygon with integer moments and a single rounded division."""
import csv
import math
import struct
import sys

with open('zones.bin', 'rb') as f, open(sys.argv[1]) as results:
    rows = csv.reader(results)
    for i in range(96):
        length, = struct.unpack('<I', f.read(4))
        coords = list(struct.iter_unpack('<dd', f.read(length)[13:]))
        scale = max(c.as_integer_ratio()[1] for p in coords for c in p)
        xy = [(int(x * scale), int(y * scale)) for x, y in coords]
        w = sx = sy = 0
        for (x, y), (u, v) in zip(xy, xy[1:]):
            cross = x * v - y * u
            w += cross
            sx += (x + u) * cross
            sy += (y + v) * cross
        expected = [abs(w) / (2 * scale**2), sx / (3 * w * scale), sy / (3 * w * scale)]
        row = next(rows)
        assert row[:2] == ['verify', str(i)] and list(map(float, row[2:])) == expected, (i, row, expected)
    assert not f.read(1)
    timings = list(rows)
    assert len(timings) == 15
    for op in ('area', 'centroid', 'hull', 'points', 'distance'):
        values = {engine: float(value) for engine, name, n, med, low, value in timings
                  if name == op and n == '96' and 0 < float(low) <= float(med) < math.inf}
        assert values.keys() == {'blood-geo', 'BloodGeo', 'GEOS'}
        assert all(math.isclose(x, values['GEOS'], rel_tol=1e-10, abs_tol=1e-10) for x in values.values()), values
    csv.writer(sys.stdout, lineterminator='\n').writerows(timings)
