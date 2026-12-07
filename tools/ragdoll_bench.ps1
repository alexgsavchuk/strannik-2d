# Ragdoll bench: runs every scenario's numeric checks (headless) and records the visual
# scenarios with Movie Maker, building a contact sheet per scenario.
#   powershell -ExecutionPolicy Bypass -File tools/ragdoll_bench.ps1            # everything
#   powershell -ExecutionPolicy Bypass -File tools/ragdoll_bench.ps1 -NumericOnly
#   powershell -ExecutionPolicy Bypass -File tools/ragdoll_bench.ps1 -Scenarios flat_melee_standing_right,flat_melee_standing_left
# Output: test_output/ragdoll/report.json (a -Scenarios run: selection/report.json), test_output/ragdoll/sheets/<scenario>.png and
# <scenario>_rest.png. Set $env:GODOT to the Godot 4.4 console executable if it isn't the
# default below.
param(
    [switch]$NumericOnly,
    [string[]]$Scenarios = @()
)
$ErrorActionPreference = "Stop"
# "-Scenarios a,b" through -File arrives as one string: split it.
$Scenarios = @($Scenarios | ForEach-Object { $_ -split "," } | Where-Object { $_ -ne "" })
$root = Split-Path -Parent $PSScriptRoot
$godot = if ($env:GODOT) { $env:GODOT } else { "$env:USERPROFILE\Downloads\Godot_v4.4.1-stable_win64.exe\Godot_v4.4.1-stable_win64_console.exe" }
$out = Join-Path $root "test_output\ragdoll"
$sheets = Join-Path $out "sheets"
New-Item -ItemType Directory -Force $sheets | Out-Null

# A) Numeric checks: all scenarios (or the given ones), one headless run.
# A selection writes its report to selection\ so it doesn't replace the full one.
$selection = if ($Scenarios.Count -gt 0) { "--scenario=" + ($Scenarios -join ",") } else { "--all" }
$reportDir = if ($Scenarios.Count -gt 0) { Join-Path $out "selection" } else { $out }
New-Item -ItemType Directory -Force $reportDir | Out-Null
& $godot --headless --path $root --fixed-fps 60 res://scenes/tests/ragdoll_bench.tscn -- $selection "--out=$reportDir" | Select-String "ragdoll bench"
if ($NumericOnly) { exit 0 }

# B) Visual checks: each visual scenario recorded with Movie Maker, then a contact sheet.
if ($Scenarios.Count -eq 0) {
    $Scenarios = & $godot --headless --path $root -s res://scripts/tests/ragdoll_list.gd | Where-Object { $_ -match "^[a-z]+_" }
}
foreach ($name in $Scenarios) {
    $frames = Join-Path $out "frames\$name"
    New-Item -ItemType Directory -Force $frames | Out-Null
    & $godot --path $root --resolution 1280x720 --fixed-fps 60 --write-movie (Join-Path $frames "frame.png") `
        res://scenes/tests/ragdoll_bench.tscn -- "--scenario=$name" --visual "--out=$frames" | Out-Null
    & $godot --path $root --resolution 640x360 -s res://scripts/tests/ragdoll_sheet.gd -- "--frames=$frames" "--sheet=$(Join-Path $sheets "$name.png")" | Out-Null
    Write-Output "sheet: $name"
}
