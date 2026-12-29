#!/usr/bin/env bash
# Usage: parity/linux.sh [COUNT] [SEED]   All comparisons with GEOS on x86-64 Linux, which is the reference, in a container:
# unit tests, 10,000,000 orientations and segment pairs, damaged WKB (parity/run.sh), the predicates (parity/relate.sh, which
# has the meaning of COUNT and SEED), and validity and repair (parity/repair.sh). Needs Docker. It uses CPUS processors (default 12).
# PLATFORM=linux/arm64 tests on arm64.
# Exits non-zero on a mismatch.
set -euo pipefail
cd "$(dirname "$0")/.."
CPUS=${CPUS:-12} PLATFORM=${PLATFORM:-linux/amd64}
docker build -q --platform "$PLATFORM" -t blood-geo:linux docker > /dev/null
mkdir -p build/linux target
exec docker run --rm --platform "$PLATFORM" --cpus "$CPUS" -e PYTHON_CPU_COUNT="$CPUS" -u "$(id -u):$(id -g)" \
	-v "$PWD:/w/blood-geo" -v "$PWD/build/linux:/w/blood-geo/target" \
	-v "$PWD/../zenc-geo:/w/zenc-geo:ro" -v "$PWD/../rattle-geo:/w/rattle-geo:ro" \
	blood-geo:linux parity/in-container.sh "${1:-200000}" "${2:-1}"
