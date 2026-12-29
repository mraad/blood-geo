#!/usr/bin/env bash
# Usage: examples/run.sh   Builds and runs the examples, and compares the output with expected.txt and pip/sample/expected.csv.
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
echo "examples: ok"
