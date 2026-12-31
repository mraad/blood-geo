# Planar measurements in geo 0.5.5

Run `bench/measures.sh 7` with Blood 0.0.28, GEOS 3.15.1 and Python 3. Save the CSV with
`bench/measures.sh 7 > measures.csv`. The script checks that each Blood and GEOS result agrees
within an absolute or relative tolerance of 1e-10 before printing the rows.

Each row times one call per pass on the same prebuilt shapes, after two warmups.
The table shows median milliseconds over seven passes at 4,096 samples.
The [Apple M4 Max, macOS](measures-m4.csv) and [NVIDIA GB10, Linux ARM64](measures-gb10.csv)
files include 32 and 512 samples, minimum times and checksums. Both runs use the CPU.

| Operation | M4 Max Blood | M4 Max GEOS | GB10 Blood | GB10 GEOS |
|---|---:|---:|---:|---:|
| area | 0.300083 | 0.003666 | 0.197585 | 0.002128 |
| length | 0.011959 | 0.002791 | 0.018576 | 0.002144 |
| perimeter | 0.012000 | 0.003417 | 0.018592 | 0.002160 |
| centroid | 0.703583 | 0.020542 | 0.427347 | 0.023649 |
| convex_hull | 0.111250 | 0.059875 | 0.109376 | 0.063185 |
| distance | 0.682500 | 13.095625 | 0.863431 | 22.902579 |
| dwithin-3.1 | 15.699292 | 13.469250 | 10.647395 | 22.954867 |
| dwithin-3.25 | 0.008583 | 0.000250 | 0.009488 | 0.000144 |
| nearest_points | 26.310500 | 13.276458 | 17.265863 | 22.915395 |

## What the numbers mean

The bank is a polygon with a zigzag edge sampled at integer x from 0 through n − 1, alternating
between y = 0 and 1. Three extra vertices close it below at y = −2. The trail follows the same
zigzag four units higher. Its minimum distance to the bank is the square root of ten.
The 3.1 query must rule out every candidate. The 3.25 query can stop at its first match.

Length uses the trail. Area, perimeter, centroid and hull use the bank. The other queries use both.
The centroid checksum adds the two coordinates, the hull checksum counts vertices including closure,
and nearest points uses the distance between the two returned coordinates. This allows ties.
Use `blood test geo smoke` for independent shape and coordinate assertions.

The packed index excludes most segments on this input, so distance benefits as the paths grow.
Area and centroid spend time on integer sums. The costs differ by operation and input size.
These are synthetic measurements. They do not predict results on arbitrary map data, especially
when many segment boxes overlap. Very short calls are sensitive to clock resolution.
