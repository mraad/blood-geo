"""Extract 32 single-shell time zones per size from the project's PIP corpus."""
import hashlib
import struct
import sys
from pathlib import Path

bins = {(50, 150): [], (300, 600): [], (1000, 2500): []}
with open(sys.argv[1], 'rb') as f:
    next(f)
    for row in f:
        wkb = bytes.fromhex(row.rsplit(b',', 1)[1].decode())
        if not wkb.startswith(struct.pack('<BIIBII', 1, 6, 1, 1, 3, 1)):
            continue
        n, = struct.unpack_from('<I', wkb, 18)
        assert len(wkb) == 22 + 16 * n
        for (low, high), group in bins.items():
            if low <= n <= high and len(group) < 32:
                group.append(wkb[9:])
        if all(len(group) == 32 for group in bins.values()):
            break
data = bytearray()
for bounds, group in bins.items():
    assert len(group) == 32, (bounds, len(group))
    for polygon in group:
        data.extend(struct.pack('<I', len(polygon)))
        data.extend(polygon)
print(sum((len(p) - 13) // 16 for group in bins.values() for p in group), hashlib.sha256(data).hexdigest())
Path('zones.bin').write_bytes(data)
