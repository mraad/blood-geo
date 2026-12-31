"""Build an isolated smoke workspace using two production packages from BloodGeo."""
from pathlib import Path
import shutil
import sys

root = Path(__file__).resolve().parents[2]
work = Path(sys.argv[1])
work.mkdir()
for name in ('geo', 'smoke'):
    shutil.copytree(root / name, work / name)
for name in ('geo_core', 'geo_geometry'):
    src = root.parent / 'BloodGeo' / 'pkg' / name
    dest = work / name
    dest.mkdir()
    for file in src.glob('*.blood'):
        if file.name.endswith('_tests.blood'):
            continue
        if file.name == 'package.blood':
            body, marker, _ = file.read_text().partition('    test_deps:')
            assert marker
            (dest / file.name).write_text(body + '}\n')
        else:
            shutil.copy(file, dest)
(work / 'workspace.blood').write_text('Workspace { members: ["geo_core","geo_geometry","geo","smoke"], toolchain: "0.0.28" }\n')


def patch(name, old, new):
    path = work / 'smoke' / (name + '.blood')
    text = path.read_text()
    assert old in text
    path.write_text(text.replace(old, new, 1))


patch('package', 'deps: [', 'deps: [Dep { name: "geo_core" }, Dep { name: "geo_geometry" }, ')
patch('geos', 'extern service Geos {', 'extern service Geos {\n    fn intersects(ctx: Context, a: Geom, b: Geom) -> i8 = "GEOSIntersects_r"')
patch('main', 'pub fn main() -> u8 fails {', 'pub fn main() -> u8 fails { geo_core.GeoError,')
patch('main', 'if args[0] == "measures"', 'if args[0] == "real" { real(std.sys.Fs.read(args[1])?, reps)?; return 0 }\n        if args[0] == "measures"')
shutil.copy(Path(__file__).with_name('real.blood'), work / 'smoke')
