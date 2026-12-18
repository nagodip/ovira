# split.ps1 - last_reply.txt ko BAATCHEET aur SCRIPT mein todta hai (BRIDGE markers se)
param([string]$File = "$PSScriptRoot\last_reply.txt")
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$t = Get-Content $File -Raw
$lines = $t -split "\r?\n"
$s = ($lines | Select-String -Pattern '^\s*# BRIDGE-TASK:' | Select-Object -First 1).LineNumber
$e = ($lines | Select-String -Pattern 'BRIDGE-RESULT:\s*(OK|FAIL)' | Select-Object -Last 1).LineNumber
if (-not $s -or -not $e -or $e -lt $s) { Write-Host "SCRIPT nahi mili (BRIDGE-TASK / BRIDGE-RESULT marker nahi)" -ForegroundColor Red; return }
$code = $lines[($s-1)..($e-1)] -join "`n"
$talk = (@($lines[0..($s-2)]) + @($lines[$e..($lines.Count-1)])) |
        Where-Object { $_.Trim() -and $_.Trim() -ne 'powershell' } | Select-Object -Unique
Write-Host "`n=== BAATCHEET ===" -ForegroundColor Cyan
$talk | ForEach-Object { Write-Host $_ }
Write-Host "`n=== SCRIPT [powershell] ===" -ForegroundColor Yellow
foreach ($l in ($code -split "`n")) {
  if ($l -match '^\s*#') { Write-Host $l -ForegroundColor Green } else { Write-Host $l -ForegroundColor White }
}
New-Item -ItemType Directory -Force "$PSScriptRoot\blocks" | Out-Null
Set-Content -Path "$PSScriptRoot\blocks\block1.ps1" -Value $code -Encoding UTF8
Write-Host "`n(saved: blocks\block1.ps1)" -ForegroundColor DarkGray
