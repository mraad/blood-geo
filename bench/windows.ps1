# Usage: bench\windows.ps1 ROUNDS PASSES CORE [THREADS...]   Times Blood, Zen C and GEOS on Windows, and prints CSV rows in the format of
# target/bench/times.csv. The programs without threads run on processor CORE. $env:TOOLS is a folder with blood\, llvm\ and geos\.
# It needs Visual Studio Build Tools, and the C code of the Zen C programs in build\zc (see bench/linux.sh).
param([int]$Rounds, [int]$Passes, [int]$Core, [Parameter(ValueFromRemainingArguments)][int[]]$Threads)
$ErrorActionPreference = 'Stop'
Set-Location "$PSScriptRoot\.."
$Z = 'build\zc'; $D = '..\zenc-geo\data\relate'; $G = "$env:TOOLS\geos"
$env:PATH = "$env:TOOLS\blood\bin;$env:TOOLS\llvm\bin;$G\bin;$env:PATH"
function Invoke-Checked($exe, [string[]]$with) { & $exe @with | Out-Host; if ($LASTEXITCODE) { throw "$exe $with : exit $LASTEXITCODE" } }
Invoke-Checked blood @('build', 'bench.main', '-o', "$Z\blood.exe")
foreach ($p in 'relate', 'batch') {
	Invoke-Checked clang @('-O3', '-ffp-contract=off', '-w', '-D_CRT_SECURE_NO_WARNINGS', '-D_CRT_NONSTDC_NO_WARNINGS', '-D_USE_MATH_DEFINES', "$Z\bench-$p.c", '-o', "$Z\zenc-$p.exe",
		'-Ibench\windows', "-I$G\include", "$G\lib\geos_c.lib")
}
# Through cmd, which starts a program with a fixed set of processors.
$mask = '{0:x}' -f (1 -shl $Core)
function Measure-One($line) { cmd /c "start /b /wait /affinity $mask $line"; if ($LASTEXITCODE) { throw "$line : exit $LASTEXITCODE" } }
for ($r = 0; $r -lt $Rounds; $r++) {
	foreach ($v in 10, 100, 1000, 10000) {
		foreach ($run in "$Z\blood.exe $D\$v.bin", "$Z\zenc-relate.exe zenc $D\$v.bin", "$Z\zenc-relate.exe geos $D\$v.bin") { Measure-One "$run $Passes" }
	}
	foreach ($t in $Threads) {
		$env:BLOOD_THREADS = $t
		& "$Z\blood.exe" "$D\100.bin" $Passes 100000
		Remove-Item Env:BLOOD_THREADS
		& "$Z\zenc-batch.exe" "$D\100.bin" 100000 $Passes $t | ForEach-Object { $f = $_.Split(','); ($f[0], "threads-$($f[4])", $f[1], $f[2], $f[3], $f[5], $f[6], $f[7]) -join ',' }
	}
}
for ($r = 0; $r -lt 2; $r++) { Measure-One "$Z\blood.exe join 5" }
