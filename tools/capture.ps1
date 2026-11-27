<#
.SYNOPSIS
    Launches the game (not the editor UI) into a named state, saves one 1280x800 PNG screenshot, and quits.

.DESCRIPTION
    Builds the editor target (skip with -SkipBuild), then runs UnrealEditor.exe -game with -state=<State> and
    -CaptureOut=<Out> in a 1280x800 window. The game's capture subsystem (Source/Gasp/.../Play/Capture) loads the
    state's map, points the fixed camera, waits for shaders and lighting to settle, saves the PNG, and quits.
    The script then checks the PNG is 1280x800.

    States live in Source/Gasp/Private/Play/Capture/GaspCaptureStates.cpp, one line each.

    Exit codes:
      0  the PNG was written and is 1280x800
      1  the capture failed (unknown state, timeout, wrong size, black image, no file); the reason is printed
      2  the build failed, or another Unreal process is already running

    The game's log goes to captures\<name>.log next to the PNG.

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File tools\capture.ps1 -State empty -Out captures\empty.png
#>
[CmdletBinding()]
param(
    # The state to launch into, for example "empty".
    [Parameter(Mandatory = $true)][string]$State,
    # Where to save the PNG. Relative paths are taken from the project root. Defaults to captures\<State>.png.
    [string]$Out,
    # Skip compiling the editor target first.
    [switch]$SkipBuild,
    # A clean capture: no HUD and no debug readout (gasp.Hud.Show 0, gasp.Vitals.Show 0), for UX to draw frames over.
    [switch]$Clean,
    # Shoot at the Steam Deck graphics settings (passes -deck; F14). Without it the PC picks its normal settings.
    [switch]$Deck,
    # Seconds to wait for the game before giving up. The first run compiles shaders and can take many minutes.
    [int]$TimeoutSeconds = 1800,
    # Engine folder. Defaults to $env:GASP_UE_ROOT, then the standard 5.8 install.
    [string]$EngineRoot = $(if ($env:GASP_UE_ROOT) { $env:GASP_UE_ROOT } else { 'C:\Program Files\Epic Games\UE_5.8' })
)

$ErrorActionPreference = 'Stop'
$Width = 1280
$Height = 800

function Fail([string]$Message, [int]$Code = 1) {
    Write-Host "Capture failed: $Message" -ForegroundColor Red
    exit $Code
}

$ProjectRoot = Split-Path -Parent $PSScriptRoot
$Project     = Join-Path $ProjectRoot 'Gasp.uproject'
$BuildBat    = Join-Path $EngineRoot 'Engine\Build\BatchFiles\Build.bat'
$GameExe     = Join-Path $EngineRoot 'Engine\Binaries\Win64\UnrealEditor.exe'

foreach ($path in @($Project, $BuildBat, $GameExe)) {
    if (-not (Test-Path $path)) { Fail "not found: $path" 2 }
}

if (-not $Out) { $Out = Join-Path 'captures' "$State.png" }
if (-not [System.IO.Path]::IsPathRooted($Out)) { $Out = Join-Path $ProjectRoot $Out }
$Out = [System.IO.Path]::GetFullPath($Out)
$LogFile = [System.IO.Path]::ChangeExtension($Out, '.log')
New-Item -ItemType Directory -Force (Split-Path -Parent $Out) | Out-Null
if (Test-Path $Out) { Remove-Item -Force $Out }

# This PC runs one Unreal process at a time.
$running = Get-Process -Name 'UnrealEditor', 'UnrealEditor-Cmd', 'Gasp*' -ErrorAction SilentlyContinue
if ($running) {
    Fail "another Unreal process is running (PID $($running.Id -join ', ')). Wait for it to finish and try again." 2
}

if (-not $SkipBuild) {
    Write-Host 'Building GaspEditor Win64 Development...'
    & $BuildBat GaspEditor Win64 Development "-Project=$Project" -WaitMutex
    if ($LASTEXITCODE -ne 0) { Fail "the build failed (exit $LASTEXITCODE)." 2 }
}

$gameArgs = @(
    "`"$Project`"", '-game',
    "-state=$State", "-CaptureOut=`"$Out`"",
    "-ResX=$Width", "-ResY=$Height", '-windowed', '-ForceRes',
    '-unattended', '-nosplash', '-nosound', '-NoLoadingScreen',
    "-abslog=`"$LogFile`""
)
if ($Clean) { $gameArgs += '-CaptureClean' }
if ($Deck) { $gameArgs += '-deck' }

Write-Host "Launching the game into state '$State' (log: $LogFile)..."
$started = Get-Date
$proc = Start-Process -FilePath $GameExe -ArgumentList $gameArgs -PassThru
if (-not $proc.WaitForExit($TimeoutSeconds * 1000)) {
    Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue
    Fail "the game did not finish within $TimeoutSeconds s and was stopped. See $LogFile"
}
$seconds = [int]((Get-Date) - $started).TotalSeconds

# The game logs "GaspCapture: OK <path>" or "GaspCapture: FAILED: <reason>".
$captureLines = @()
if (Test-Path $LogFile) {
    $captureLines = @(Select-String -Path $LogFile -Pattern 'GaspCapture: (OK|FAILED)' | ForEach-Object { $_.Line })
}
$failed = $captureLines | Where-Object { $_ -match 'GaspCapture: FAILED: (.*)$' } | Select-Object -First 1
if ($failed) {
    $null = $failed -match 'GaspCapture: FAILED: (.*)$'
    Fail $Matches[1]
}
if (-not ($captureLines | Where-Object { $_ -match 'GaspCapture: OK' })) {
    Fail "the game exited (code $($proc.ExitCode)) without reporting a capture. See $LogFile"
}
if (-not (Test-Path $Out)) { Fail "the game reported success but $Out does not exist." }

Add-Type -AssemblyName System.Drawing
$image = [System.Drawing.Image]::FromFile($Out)
try { $size = "$($image.Width)x$($image.Height)" } finally { $image.Dispose() }
if ($size -ne "${Width}x${Height}") { Fail "$Out is $size, expected ${Width}x${Height}." }

Write-Host "Saved $Out ($size, $seconds s)." -ForegroundColor Green
exit 0
