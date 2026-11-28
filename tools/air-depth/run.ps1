# Builds and runs the F20 air-depth calculator: the game's own Source/Gasp/Private/Sim files, compiled unchanged with
# the Visual C++ compiler against the small stand-in in shim/. No Unreal process runs and nothing in the game changes.
#   powershell -ExecutionPolicy Bypass -File tools\air-depth\run.ps1
# The program and its object files go to Saved/AirDepth (git-ignored). Exit code: the compiler's, else the program's
# (0: every check against the game's known numbers passed; 1: one failed).
param([string]$VcVars = 'F:\VS2022\VC\Auxiliary\Build\vcvars64.bat')
$ErrorActionPreference = 'Stop'
$root = (Resolve-Path (Join-Path $PSScriptRoot '..\..')).Path
$out = Join-Path $root 'Saved\AirDepth'
New-Item -ItemType Directory -Force $out | Out-Null
$sim = Join-Path $root 'Source\Gasp\Private\Sim'
$names = 'GaspAtmosphere', 'GaspBuoyancy', 'GaspFluids', 'GaspHeat', 'GaspEngine', 'GaspAltitudeHold', 'GaspHull', 'GaspRigSim'
$sources = (@($names | ForEach-Object { '"{0}\{1}.cpp"' -f $sim, $_ }) + ('"{0}\air-depth.cpp"' -f $PSScriptRoot)) -join ' '
$exe = Join-Path $out 'air-depth.exe'
$lines = @(
    '@echo off',
    ('call "{0}" >nul 2>&1' -f $VcVars),
    ('cd /d "{0}"' -f $out),
    ('cl /nologo /std:c++20 /O2 /fp:precise /EHsc /utf-8 /W3 /I"{0}\shim" /I"{1}\Source\Gasp\Public" {2} /Fe:"{3}" >build.log' -f $PSScriptRoot, $root, $sources, $exe)
)
$bat = Join-Path $out 'build.bat'
[IO.File]::WriteAllLines($bat, $lines)
& cmd.exe /c $bat
if ($LASTEXITCODE -ne 0) { Get-Content (Join-Path $out 'build.log'); exit 2 }
& $exe
exit $LASTEXITCODE
