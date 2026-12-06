param(
  [switch]$Push
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$propPath = Join-Path $root "module\module.prop"
$propText = Get-Content $propPath -Raw
$version = if ($propText -match "(?m)^version=(.+)$") { $Matches[1].Trim() } else { "v1.0.0" }

python (Join-Path $root "tools\release\prepare.py") local
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }

$zipPath = Join-Path $root "dist\HyperOS4-AutoVPN-$version.zip"

if ($Push) {
  $remote = "/sdcard/Download/HyperOS4-AutoVPN-$version.zip"
  adb push $zipPath $remote
  if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
  Write-Host "Pushed to: $remote" -ForegroundColor Cyan
}
