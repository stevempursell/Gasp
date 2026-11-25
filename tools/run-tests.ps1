<#
.SYNOPSIS
    Builds the Gasp editor target and runs every Gasp automation test headless.

.DESCRIPTION
    Runs UnrealEditor-Cmd.exe with -nullrhi and -unattended, runs the tests whose names start with the filter
    (default "Gasp"), reads the JSON report Unreal writes, prints one line per test and a summary, and exits:
      0  every test passed
      1  a test failed, or no test ran, or the report is missing
      2  the build failed, or another Unreal Editor is already running

    The report and the full log go to TestResults\ at the project root (ignored by git).

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File tools\run-tests.ps1

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File tools\run-tests.ps1 -Filter Gasp.Sim -SkipBuild
#>
[CmdletBinding()]
param(
    # Test name prefix passed to "Automation RunTests".
    [string]$Filter = 'Gasp',
    # Skip compiling the editor target first.
    [switch]$SkipBuild,
    # Run even when another Unreal Editor is open (this PC should run only one at a time).
    [switch]$AllowConcurrentEditor,
    # Engine folder. Defaults to $env:GASP_UE_ROOT, then the standard 5.8 install.
    [string]$EngineRoot = $(if ($env:GASP_UE_ROOT) { $env:GASP_UE_ROOT } else { 'C:\Program Files\Epic Games\UE_5.8' })
)

$ErrorActionPreference = 'Stop'

$ProjectRoot = Split-Path -Parent $PSScriptRoot
$Project     = Join-Path $ProjectRoot 'Gasp.uproject'
$BuildBat    = Join-Path $EngineRoot 'Engine\Build\BatchFiles\Build.bat'
$EditorCmd   = Join-Path $EngineRoot 'Engine\Binaries\Win64\UnrealEditor-Cmd.exe'
$ResultsDir  = Join-Path $ProjectRoot 'TestResults'
$ReportDir   = Join-Path $ResultsDir 'Report'
$LogFile     = Join-Path $ResultsDir 'Automation.log'

foreach ($path in @($Project, $BuildBat, $EditorCmd)) {
    if (-not (Test-Path $path)) {
        Write-Host "Not found: $path" -ForegroundColor Red
        exit 2
    }
}

if (-not $AllowConcurrentEditor) {
    $running = Get-Process -Name 'UnrealEditor', 'UnrealEditor-Cmd' -ErrorAction SilentlyContinue
    if ($running) {
        Write-Host "An Unreal Editor is already running (PID $($running.Id -join ', ')). Close it, or pass -AllowConcurrentEditor." -ForegroundColor Red
        exit 2
    }
}

if (-not $SkipBuild) {
    Write-Host 'Building GaspEditor Win64 Development...'
    & $BuildBat GaspEditor Win64 Development "-Project=$Project" -WaitMutex
    if ($LASTEXITCODE -ne 0) {
        Write-Host "Build failed (exit $LASTEXITCODE)." -ForegroundColor Red
        exit 2
    }
}

if (Test-Path $ReportDir) { Remove-Item -Recurse -Force $ReportDir }
New-Item -ItemType Directory -Force $ReportDir | Out-Null

$editorArgs = @(
    "`"$Project`"",
    "-ExecCmds=`"Automation RunTests $Filter;Quit`"",
    '-TestExit="Automation Test Queue Empty"',
    "-ReportExportPath=`"$ReportDir`"",
    '-unattended', '-nullrhi', '-nosplash', '-nopause', '-nosound', '-stdout', '-FullStdOutLogOutput',
    "-abslog=`"$LogFile`""
)

Write-Host "Running automation tests matching '$Filter' headless..."
$proc = Start-Process -FilePath $EditorCmd -ArgumentList $editorArgs -NoNewWindow -Wait -PassThru `
    -RedirectStandardOutput (Join-Path $ResultsDir 'stdout.txt') -RedirectStandardError (Join-Path $ResultsDir 'stderr.txt')
$editorExit = $proc.ExitCode

$reportFile = Join-Path $ReportDir 'index.json'
if (-not (Test-Path $reportFile)) {
    Write-Host "No test report was written (editor exit $editorExit). See $LogFile" -ForegroundColor Red
    exit 1
}

$report = Get-Content -Raw -Encoding UTF8 $reportFile | ConvertFrom-Json

foreach ($test in $report.tests) {
    $colour = if ($test.state -eq 'Success') { 'Green' } else { 'Red' }
    Write-Host ("  {0,-8} {1}" -f $test.state, $test.fullTestPath) -ForegroundColor $colour
    if ($test.state -ne 'Success') {
        foreach ($entry in $test.entries) {
            if ($entry.event.type -in @('Error', 'Warning')) {
                Write-Host ("           {0}: {1}" -f $entry.event.type, $entry.event.message) -ForegroundColor $colour
            }
        }
    }
}

$total = @($report.tests).Count
Write-Host ("{0} tests: {1} passed, {2} passed with warnings, {3} failed, {4} not run. Editor exit {5}." -f `
    $total, $report.succeeded, $report.succeededWithWarnings, $report.failed, $report.notRun, $editorExit)

if ($total -eq 0) {
    Write-Host "No tests matched '$Filter'." -ForegroundColor Red
    exit 1
}
if ($report.failed -gt 0 -or $report.notRun -gt 0 -or $editorExit -ne 0) {
    Write-Host 'FAILED' -ForegroundColor Red
    exit 1
}
Write-Host 'PASSED' -ForegroundColor Green
exit 0
