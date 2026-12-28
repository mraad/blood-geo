#!/usr/bin/env bash
# Usage: examples/run.sh   Builds and runs the examples, and compares the output with expected.txt.
set -euo pipefail
cd "$(dirname "$0")/.."
export PATH=$HOME/.local/blood:$PATH
mkdir -p target
blood build examples.main -o target/examples
target/examples | diff examples/expected.txt -
echo "examples: ok"
