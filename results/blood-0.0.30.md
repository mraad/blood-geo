# geo 0.5.10 with Blood 0.0.30

2027-01-01. Both builds used GEOS 3.15.1 for comparison. The geometry code is unchanged from the previous revision.

| Check | macOS arm64 | Linux arm64 |
|---|---:|---:|
| Workspace tests passed | 91 of 91 | 91 of 91 |
| Arithmetic cases per build, release and dev | 10,000,000 | 10,000,000 |
| Fused operations in either build | 0 | 0 |
| Damaged WKB records | 5,000,000 | 5,000,000 |
| Predicate pairs judged exactly | 30,918 | 30,893 |
| Shapes checked for validity with exact arithmetic | 90,028 | 89,999 |
| Repairs checked | RE30,918 | 72,355 |

Both platforms passed check, lint and the examples, including the Git dependency test.
The exact judge found no wrong predicate or validity answers. WKB and repair checks found no mismatches.
The arithmetic judge checks every difference from GEOS and a sample of the agreements.

On macOS, run `./smoke.sh` with its default seed, then run the following commands.

```sh
parity/run.sh 5000000 27010130
parity/relate.sh 200000 27010130
parity/exact.sh 40000 27010130
parity/repair.sh 90000 27010130
```

On Linux, the Docker container ran `parity/in-container.sh 200000 27010131`.

## Mac timing

The smoke test flagged GEOS area at 0.533 ms against 0.495 ms for Zen C. All checksums matched.
After parity finished, I ran the GEOS load and area steps on the same 10,000 polygons for eight rounds,
reversing the order each round. The median of the 31-pass area medians was 0.496 ms for Blood 0.0.30,
0.479 ms for Blood 0.0.28 and 0.495 ms for Zen C. The gap from Zen C fell below the 5% warning threshold.
This measures calls to GEOS in the smoke program, not the area algorithm in the library.
