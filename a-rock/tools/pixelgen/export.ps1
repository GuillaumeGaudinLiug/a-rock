# export.ps1 — réexporte la planche .png d'un .ase (après retouche dans LibreSprite).
# Usage : powershell -ExecutionPolicy Bypass -File tools\pixelgen\export.ps1 ressources\SpritesSheets\ui\earth_spin.ase
# Produit earth_spin.png (frames côte à côte) à côté du .ase. Godot n'utilise que le .png.
param([Parameter(Mandatory = $true)][string]$Ase)
$ErrorActionPreference = "Stop"

$LibreSprite = "C:\Program Files\LibreSprite\libresprite.exe"
$AsePath = Resolve-Path $Ase
$PngPath = [System.IO.Path]::ChangeExtension($AsePath, ".png")

& $LibreSprite -b "$AsePath" --sheet "$PngPath" --sheet-type horizontal | Out-Null
Write-Output "export : $PngPath"
