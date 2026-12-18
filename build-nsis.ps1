# build-nsis.ps1 - dist\bundle ko NSIS se Setup.exe mein pack karta hai
param(
    [string]$Bundle   = "$PSScriptRoot\dist\bundle",
    [string]$OutDir   = "$PSScriptRoot\dist",
    [string]$Version  = "1.0.0",
    [string]$Makensis = "C:\Program Files (x86)\NSIS\makensis.exe"
)
$ErrorActionPreference = "Stop"
if (-not (Test-Path "$Bundle\AI-Terminal-Bridge.exe")) { throw "Bundle nahi mila: $Bundle" }
if (-not (Test-Path $Makensis)) { throw "makensis nahi mila: $Makensis" }
New-Item -ItemType Directory -Force $OutDir | Out-Null
Write-Host "==> makensis chala raha hoon" -ForegroundColor Cyan
& $Makensis /V2 "/DBUNDLE=$Bundle" "/DOUTDIR=$OutDir" "/DVERSION=$Version" "/DPATHTOOL=$PSScriptRoot\nsis\pathtool.ps1" "$PSScriptRoot\nsis\setup.nsi"
if ($LASTEXITCODE -ne 0) { throw "makensis fail hua (exit $LASTEXITCODE)" }
"Ban gaya: $OutDir\AI-Terminal-Bridge-Setup.exe"
"BRIDGE-RESULT: OK"
