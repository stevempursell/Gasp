<#
.SYNOPSIS
    Runs the benchmark route (backlog F14) at 1280x800 and prints its summary.

.DESCRIPTION
    Launches the game with -GaspBench in a 1280x800 window: from the editor build (UnrealEditor.exe -game, the default)
    or from a packaged build (-Exe <path to Gasp.exe>). The game plays the fixed route (GaspBenchmark.cpp), writes
    bench-<date>-<profile>.csv and .txt to -OutDir, and quits. This script waits, checks the CSV exists, and prints
    the text summary.

    Profiles: -Profile deck (the Steam Deck settings), normal, or auto (let the game detect; on a PC that is normal).

    Exit codes:
      0  the benchmark finished and wrote its CSV
      1  it failed (a scene did not load, no CSV, timeout); the reason is printed
      2  the build failed, or another Unreal process is already running

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File tools\bench.ps1 -Profile deck

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File tools\bench.ps1 -Profile normal -Exe F:\Builds\gasp-f14\Windows\Gasp.exe
#>
[CmdletBinding()]
param(
    [ValidateSet('deck', 'normal', 'auto')][string]$Profile = 'deck',
    # A packaged Gasp.exe. Without it, the editor build runs the game (uncooked; the first run compiles shaders).
    [string]$Exe,
    # Where the CSV and summary go. Defaults to benchmarks\ at the project root (git-ignored).
    [string]$OutDir,
    # Remove the frame cap for the run, to see the headroom.
    [switch]$Uncapped,
    # Skip compiling the editor target first (ignored with -Exe).
    [switch]$SkipBuild,
    # Extra arguments for the game, for example '-dx11'.
    [string]$ExtraArgs = '',
    [int]$TimeoutSeconds = 1800,
    [string]$EngineRoot = $(if ($env:GASP_UE_ROOT) { $env:GASP_UE_ROOT } else { 'C:\Program Files\Epic Games\UE_5.8' })
)

$ErrorActionPreference = 'Stop'

function Fail([string]$Message, [int]$Code = 1) {
    Write-Host "Benchmark failed: $Message" -ForegroundColor Red
    exit $Code
}

$ProjectRoot = Split-Path -Parent $PSScriptRoot
$Project     = Join-Path $ProjectRoot 'Gasp.uproject'
$BuildBat    = Join-Path $EngineRoot 'Engine\Build\BatchFiles\Build.bat'
$EditorExe   = Join-Path $EngineRoot 'Engine\Binaries\Win64\UnrealEditor.exe'

if (-not $OutDir) { $OutDir = Join-Path $ProjectRoot 'benchmarks' }
if (-not [System.IO.Path]::IsPathRooted($OutDir)) { $OutDir = Join-Path $ProjectRoot $OutDir }
$OutDir = [System.IO.Path]::GetFullPath($OutDir)
New-Item -ItemType Directory -Force $OutDir | Out-Null

# This PC runs one Unreal process at a time.
$running = Get-Process -Name 'UnrealEditor', 'UnrealEditor-Cmd', 'Gasp*', 'UnrealGame*' -ErrorAction SilentlyContinue
if ($running) {
    Fail "another Unreal process is running (PID $($running.Id -join ', ')). Wait for it to finish and try again." 2
}

$stamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$LogFile = Join-Path $OutDir "bench-$stamp-$Profile.log"

$gameArgs = @()
if ($Exe) {
    if (-not (Test-Path $Exe)) { Fail "not found: $Exe" 2 }
    $GameExe = $Exe
} else {
    foreach ($path in @($Project, $BuildBat, $EditorExe)) {
        if (-not (Test-Path $path)) { Fail "not found: $path" 2 }
    }
    if (-not $SkipBuild) {
        Write-Host 'Building GaspEditor Win64 Development...'
        & $BuildBat GaspEditor Win64 Development "-Project=$Project" -WaitMutex
        if ($LASTEXITCODE -ne 0) { Fail "the build failed (exit $LASTEXITCODE)." 2 }
    }
    $GameExe = $EditorExe
    $gameArgs += @("`"$Project`"", '-game')
}

$gameArgs += @(
    '-GaspBench', "-BenchOut=`"$OutDir`"",
    '-ResX=1280', '-ResY=800', '-windowed', '-ForceRes',
    '-unattended', '-nosplash', '-nosound', '-NoLoadingScreen',
    "-abslog=`"$LogFile`""
)
if ($Profile -eq 'deck') { $gameArgs += '-deck' }
if ($Profile -eq 'normal') { $gameArgs += '-nodeck' }
if ($Uncapped) { $gameArgs += '-BenchUncapped' }
if ($ExtraArgs) { $gameArgs += $ExtraArgs }

Write-Host "Running the benchmark ($Profile profile) with $GameExe (log: $LogFile)..."
$started = Get-Date
$proc = Start-Process -FilePath $GameExe -ArgumentList $gameArgs -PassThru
if (-not $proc.WaitForExit($TimeoutSeconds * 1000)) {
    Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue
    Fail "the game did not finish within $TimeoutSeconds s and was stopped. See $LogFile"
}
$seconds = [int]((Get-Date) - $started).TotalSeconds

$lines = @()
if (Test-Path $LogFile) {
    $lines = @(Select-String -Path $LogFile -Pattern 'GaspBench: (OK|FAILED)' | ForEach-Object { $_.Line })
}
$failed = $lines | Where-Object { $_ -match 'GaspBench: FAILED: (.*)$' } | Select-Object -First 1
if ($failed) {
    $null = $failed -match 'GaspBench: FAILED: (.*)$'
    Fail $Matches[1]
}
$ok = $lines | Where-Object { $_ -match 'GaspBench: OK (.*)$' } | Select-Object -First 1
if (-not $ok) { Fail "the game exited (code $($proc.ExitCode)) without finishing the benchmark. See $LogFile" }
$null = $ok -match 'GaspBench: OK (.*)$'
$csv = $Matches[1].Trim()
if (-not (Test-Path $csv)) { Fail "the game reported $csv but it does not exist." }

$summary = [System.IO.Path]::ChangeExtension($csv, '.txt')
if (Test-Path $summary) { Get-Content $summary | Write-Host }
Write-Host "Wrote $csv ($seconds s)." -ForegroundColor Green
exit 0
