# build.ps1 — spec JSON -> frames PNG (Godot) -> .ase (LibreSprite) -> planche .png (LibreSprite)
#
# Usage (depuis n'importe où) :
#   powershell -ExecutionPolicy Bypass -File tools\pixelgen\build.ps1 tools\pixelgen\specs\earth_spin.json
#   ... -Force   pour écraser un .ase existant (ATTENTION : perd les retouches faites dans LibreSprite)
#
# Le .ase est la source : une fois retouché dans LibreSprite, on ne régénère plus,
# on réexporte seulement la planche avec export.ps1.
param(
	[Parameter(Mandatory = $true)][string]$Spec,
	[switch]$Force
)
$ErrorActionPreference = "Stop"

$Godot = "C:\Users\guill\Documents\Godot_v4.7.2-stable_win64_console.exe"
$LibreSprite = "C:\Program Files\LibreSprite\libresprite.exe"
$ProjectDir = Resolve-Path (Join-Path $PSScriptRoot "..\..")

$SpecPath = Resolve-Path $Spec
$SpecData = Get-Content $SpecPath -Raw | ConvertFrom-Json
$Name = $SpecData.name
$Dest = Join-Path $ProjectDir $SpecData.dest          # chemin sans extension
$AsePath = "$Dest.ase"

if ((Test-Path $AsePath) -and -not $Force) {
	Write-Error "$AsePath existe déjà (peut-être retouché). Utilise export.ps1, ou -Force pour régénérer."
}

$Tmp = Join-Path $env:TEMP "pixelgen\$Name"
if (Test-Path $Tmp) { Remove-Item $Tmp -Recurse -Force }
New-Item -ItemType Directory -Force $Tmp | Out-Null
New-Item -ItemType Directory -Force (Split-Path $Dest -Parent) | Out-Null

# 1. Frames PNG
& $Godot --headless --script (Join-Path $PSScriptRoot "pixelgen.gd") -- "$SpecPath" "$Tmp" | Where-Object { $_ -like "pixelgen*" }

# 2. .ase : LibreSprite charge toute la suite _00, _01… comme une animation
Push-Location $Tmp
& $LibreSprite -b "$($Name)_00.png" --save-as "$AsePath" | Out-Null
Pop-Location

# 3. Planche PNG pour Godot
& (Join-Path $PSScriptRoot "export.ps1") $AsePath
