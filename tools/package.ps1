<#
.SYNOPSIS
    Packages a Development build of the game for Windows into a folder outside the repo.
.DESCRIPTION
    Runs Unreal's BuildCookRun. The Visual C++ runtime is copied next to the game (app-local prerequisites), so the
    build runs on a Steam Deck under Proton, or on a PC without the runtime installed, with nothing to install.
    Only one Unreal process may run on this PC at a time: the script stops if one is already running.
.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File tools\package.ps1 -Out F:\Builds\gasp-f16
#>
param(
    [Parameter(Mandatory = $true)] [string] $Out,
    [ValidateSet('Development', 'Shipping')] [string] $Config = 'Development'
)

$ErrorActionPreference = 'Stop'
$Root = Split-Path -Parent $PSScriptRoot
$Project = Join-Path $Root 'Gasp.uproject'
$Uat = 'C:\Program Files\Epic Games\UE_5.8\Engine\Build\BatchFiles\RunUAT.bat'
$AppLocal = 'C:\Program Files\Epic Games\UE_5.8\Engine\Binaries\ThirdParty\AppLocalDependencies'

$Running = Get-Process -Name 'UnrealEditor*', 'Gasp*' -ErrorAction SilentlyContinue
if ($Running) {
    Write-Host "Another Unreal process is running ($($Running.Name -join ', ')). Close it first."
    exit 2
}

& $Uat BuildCookRun "-project=$Project" -noP4 -platform=Win64 "-clientconfig=$Config" `
    -build -cook -stage -pak -archive "-archivedirectory=$Out" "-applocaldirectory=$AppLocal" -utf8output
$Code = $LASTEXITCODE
if ($Code -ne 0) { Write-Host "Packaging failed (exit $Code)."; exit 1 }

$Crt = Get-ChildItem -Path (Join-Path $Out 'Windows') -Recurse -Filter 'vcruntime140.dll' -ErrorAction SilentlyContinue
if (-not $Crt) { Write-Host 'Packaged, but the Visual C++ runtime is missing from the build.'; exit 1 }
Write-Host "Packaged to $Out\Windows, with the Visual C++ runtime included."
exit 0
