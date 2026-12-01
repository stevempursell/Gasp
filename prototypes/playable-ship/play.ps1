# Opens the playable ship. You can run it from any folder.
$godot = Join-Path $env:USERPROFILE 'Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe'
if (-not (Test-Path -LiteralPath $godot)) {
    Write-Host "Can't find Godot 4.7.2. It should be here: $godot"
    exit 1
}
Start-Process -FilePath $godot -ArgumentList @('--path', "`"$PSScriptRoot`"")
