
Write-Host "=== AI TERMINAL BRIDGE ===" -ForegroundColor Cyan
Write-Host "Environment Detection Started"

Write-Host "`n[1] Windows"
Get-CimInstance Win32_OperatingSystem |
    Select-Object Caption, OSArchitecture, Version

Write-Host "`n[2] PowerShell"
$PSVersionTable.PSVersion

Write-Host "`n[3] Python"
Get-Command py, python -ErrorAction SilentlyContinue |
    Select-Object Name, Source

Write-Host "`n[4] Node.js"
Get-Command node, npm -ErrorAction SilentlyContinue |
    Select-Object Name, Source

Write-Host "`n[5] Git"
Get-Command git -ErrorAction SilentlyContinue |
    Select-Object Name, Source

Write-Host "`n[6] Browsers"
$browserPaths = @(
    "$env:ProgramFiles\Google\Chrome\Application\chrome.exe",
    "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe",
    "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe",
    "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe"
)

foreach ($path in $browserPaths) {
    if (Test-Path $path) {
        Write-Host "FOUND: $path" -ForegroundColor Green
    }
}

Write-Host "`n[7] Internet"
Test-NetConnection 1.1.1.1 -Port 443 -InformationLevel Quiet

Write-Host "`n=== DETECTION COMPLETE ===" -ForegroundColor Cyan
