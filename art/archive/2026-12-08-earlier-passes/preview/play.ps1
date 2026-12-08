# Opens the pixel-art preview. You can run it from any folder.
# On this PC, Godot runs at about 6 frames a second with screen sync on. So we turn it off, and limit the
# frame rate so the graphics card doesn't run flat out.
# Add -Capture to take the screenshots in captures\ and close by itself.
param([switch]$Capture)
$godot = Join-Path $env:USERPROFILE 'Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe'
if (-not (Test-Path -LiteralPath $godot)) {
    Write-Host "Can't find Godot 4.7.2. It should be here: $godot"
    exit 1
}
$godotArgs = @('--path', "`"$PSScriptRoot`"", '--disable-vsync', '--max-fps', '120')
if ($Capture) { $godotArgs += @('--', '--capture') }
Start-Process -FilePath $godot -ArgumentList $godotArgs
