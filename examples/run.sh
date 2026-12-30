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
