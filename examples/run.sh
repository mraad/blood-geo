#!/usr/bin/env bash
# Usage: examples/run.sh   Builds and runs the examples, and compares the output with expected.txt and pip/sample/expected.csv.
# Then it uses `geo` as another project does: as a Git package, where Blood checks the `caps` of the library itself.
set -euo pipefail
cd "$(dirname "$0")/.."
export PATH=$HOME/.local/blood:$PATH
mkdir -p target/pip-bad
blood build examples.main -o target/examples
blood build pip.main -o target/pip
target/examples | diff examples/expected.txt -
target/pip examples/pip/sample target/pip.csv
diff examples/pip/sample/expected.csv target/pip.csv
cp examples/pip/sample/zones.csv target/pip-bad/
for row in '1,' '1,x' '1,,0' '1,,zz' '1,,0101'; do
	printf 'id,label,wkb\n%s\n' "$row" > target/pip-bad/points.csv
	code=0; target/pip target/pip-bad target/pip-bad.csv 2> target/pip-bad.err || code=$?
	[ $code = 1 ] && grep -q 'points.csv, line 2' target/pip-bad.err || { cat target/pip-bad.err; echo "FAIL: pip and the row '$row'"; exit 1; }
done
# Headers, aliases, limits and failure after the first batch.
python3 - <<'PY'
from pathlib import Path
import os, subprocess, tempfile
sample = Path('examples/pip/sample')
with tempfile.TemporaryDirectory(dir='target') as folder:
    root = Path(folder)
    points, zones = root/'points.csv', root/'zones.csv'
    for file in (points, zones):
        file.write_bytes((sample/file.name).read_bytes())
    def run(path, expected=1):
        result = subprocess.run(['target/pip', root, path], capture_output=True)
        assert result.returncode == expected, result
        return result.stderr
    link, hard = root/'link', root/'hard'
    link.symlink_to(points.name)
    os.link(zones, hard)
    for path in (zones, points, link, hard):
        assert b'separate regular file' in run(path)
    assert link.is_symlink()
    for file in (points, zones):
        assert file.read_bytes() == (sample/file.name).read_bytes()
    out = root/'out.csv'
    run(out, 0)
    assert out.stat().st_mode & 0o777 == 0o600
    out.chmod(0o640)
    out.write_bytes(b'previous')
    from struct import pack
    original = zones.read_bytes()
    bow = pack('<BIII10d', 1, 3, 1, 5, 0, 0, 2, 2, 2, 0, 0, 2, 0, 0)
    zones.write_bytes(b'id,name,wkb\n1,bow,' + bow.hex().encode() + b'\n')
    run(out)
    assert out.read_bytes() == b'previous'
    zones.write_bytes(original)
    original = points.read_bytes()
    empty = pack('<BIdd', 1, 1, float('nan'), float('nan'))
    points.write_bytes(b'id,label,wkb\n1,,' + empty.hex().encode() + b'\n')
    run(out)
    assert out.read_bytes() == b'previous'
    points.write_bytes(original)
    header, row = points.read_bytes().splitlines(keepends=True)[:2]
    for bad in (b'', row, b'id,name,wkb\n'+row, header+b'"a,b"'+row[1:],
                header+row[1:], header+b'1,'+b'x'*4096+row[3:], header+row.rstrip()+b'00\n'):
        points.write_bytes(bad)
        assert b'points.csv, line' in run(out)
        assert out.read_bytes() == b'previous'
    points.write_bytes(header + row*65536 + b'bad\n')
    assert b'line 65538' in run(out)
    assert out.read_bytes() == b'previous'
    points.write_bytes(header + row*65537)
    mask = os.umask(0o077)
    try:
        run(out, 0)
    finally:
        os.umask(mask)
    assert out.stat().st_mode & 0o777 == 0o640
    assert out.read_bytes() == b'point,zones,zone\n'+b'1,1,1\n'*65537
    # Count across zone groups and keep the first match in file order.
    title, west, lake = zones.read_bytes().splitlines(keepends=True)[:3]
    zones.write_bytes(title + lake*32 + west + west.replace(b'1,', b'9,', 1)*64)
    points.write_bytes(header + row*4)
    run(out, 0)
    assert out.read_bytes() == b'point,zones,zone\n'+b'1,65,1\n'*4
PY
rm -rf target/git-package
mkdir -p target/git-package/{repo,project}
cp -R geo target/git-package/repo/
git -C target/git-package/repo init -q
git -C target/git-package/repo add .
git -C target/git-package/repo -c user.name=test -c user.email=test@example.invalid -c commit.gpgsign=false commit -qm test
rev=$(git -C target/git-package/repo rev-parse HEAD)
cat > target/git-package/project/package.blood <<EOF
Package {
    name: "project"
    entry: "project.main"
    deps: [Dep { name: "geo", caps: [.Scheduler], source: .Git { url: "file://$PWD/target/git-package/repo", rev: "$rev", path: "geo" } }]
}
EOF
cat > target/git-package/project/main.blood <<'EOF'
namespace project

fn main() fails { geo.Error, geo.RelateError, std.sys.IoError } {
    provide { std.sys.Host, std.tasks.PoolTasks } {
        let point = geo.Geom.from_wkb([1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])?
        std.sys.Stdio.write_out("pairs: ${geo.par_join([point.clone()], [point], .Intersects)?.len()}\n")?
    }
}
EOF
out=$(cd target/git-package/project && blood pkg lock > /dev/null && blood run .)
[ "$out" = "pairs: 1" ] || { echo "$out"; echo "FAIL: geo as a Git package"; exit 1; }
echo "examples: ok"
