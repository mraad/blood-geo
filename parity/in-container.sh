#!/usr/bin/env bash
# The work of parity/linux.sh, inside the container. It also works on a machine that has what docker/Dockerfile installs.
set -euo pipefail
T=target/arithmetic rc=0
uname -sm
blood check && blood lint && blood test geo smoke
rm -rf $T; mkdir -p $T
g++ -O2 -std=c++17 -ffp-contract=off -DUSE_UNSTABLE_GEOS_CPP_API ../rattle-geo/parity/primitives.cpp -o $T/primitives -lgeos
for mode in "" --dev; do
	# shellcheck disable=SC2086
	blood build smoke.main $mode -o "$T/ours$mode"
	seq 0 9 | xargs -P 10 -I{} bash -c 'at=$0/{}; $0/primitives gen "$2" {}000000 1000000 > $at.cases && $0/primitives run < $at.cases > $at.geos &&
		"$1" primitives < $at.cases > $at.ours && python3 -I parity/signs.py $at.cases $at.ours $at.geos; e=$?; rm -f $at.*; exit $e' $T "$T/ours$mode" "$2" || rc=1
	objdump -d "$T/ours$mode" > $T/asm
	fused=$(grep -cwE 'vfn?m(add|sub)[0-9a-z]*|fn?m(add|sub)|fml[as]' $T/asm || true) products=$(grep -cwE 'v?mul[sp]d|fmul' $T/asm || true)
	echo "smoke $mode: $products products, $fused fused"
	[ "$fused" = 0 ] && [ "$products" -gt 0 ] || rc=1
done
parity/run.sh 5000000 "$2" > target/run.log 2>&1 || rc=1
tail -1 target/run.log
parity/relate.sh "$1" "$2" || rc=1
parity/exact.sh "$(($1 / 5))" "$2" || rc=1
parity/repair.sh "$1" "$2" || rc=1
[ $rc = 0 ] && echo "linux: ok" || echo "linux: FAILED"
exit $rc
