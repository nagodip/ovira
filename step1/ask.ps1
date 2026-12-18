# ask.ps1 v3 - jawab ko BAATCHEET aur SCRIPT mein alag karke dikhata hai
param([Parameter(Mandatory=$true)][string]$Text, [int]$TimeoutSec = 180)
[Console]::OutputEncoding = [Text.Encoding]::UTF8
$h = @{ "X-Bridge-Token" = "step1-token" }
$base = "http://127.0.0.1:8765"
$F = ([string][char]96) * 3

function Clean-Reply([string]$s) {
    $s = $s -replace '^\s*Claude responded:\s*', ''
    $s = $s -replace '\s*(just now|\d+\s+(second|minute|hour)s?\s+ago)\s*$', ''
    return $s.Trim()
}

$cur = Invoke-RestMethod "$base/reply" -Headers $h
$seq = if ($cur.seq) { [int]$cur.seq } else { 0 }
& "$PSScriptRoot\say.ps1" $Text | Out-Null
Write-Host "bheja, jawab ka intezaar..." -ForegroundColor Cyan
$t0 = Get-Date
while (((Get-Date) - $t0).TotalSeconds -lt $TimeoutSec) {
    Start-Sleep -Seconds 2
    $r = Invoke-RestMethod "$base/reply" -Headers $h
    if ($r.seq -and [int]$r.seq -gt $seq) {
        $clean = Clean-Reply $r.text
        Set-Content -Path "$PSScriptRoot\last_reply.txt" -Value $clean -Encoding UTF8

        # code blocks nikalo
        $rx = [regex]::new("(?s)$F([\w-]*)[ \t]*\r?\n(.*?)\r?\n?$F")
        $ms = $rx.Matches($clean)
        $talk = $rx.Replace($clean, "").Trim()

        Write-Host "`n=== BAATCHEET ===" -ForegroundColor Cyan
        if ($talk) { Write-Host $talk } else { Write-Host "(kuch nahi)" -ForegroundColor DarkGray }

        $dir = "$PSScriptRoot\blocks"; New-Item -ItemType Directory -Force $dir | Out-Null
        $n = 0
        foreach ($m in $ms) {
            $n++
            $lang = if ($m.Groups[1].Value) { $m.Groups[1].Value.ToLower() } else { "unknown" }
            $code = $m.Groups[2].Value
            Write-Host "`n=== SCRIPT $n  [$lang] ===" -ForegroundColor Yellow
            foreach ($line in ($code -split "\r?\n")) {
                if ($line -match '^\s*#') { Write-Host $line -ForegroundColor Green }   # comments: light green
                else { Write-Host $line -ForegroundColor White }                       # asli script
            }
            $ext = if ($lang -in @("powershell","ps1","pwsh")) { "ps1" } else { "txt" }  # sirf SAVE, kabhi run nahi
            Set-Content -Path "$dir\block$n.$ext" -Value $code -Encoding UTF8
        }
        if ($n -eq 0) { Write-Host "`n(koi code block nahi mila)" -ForegroundColor DarkGray }
        Write-Host "`n(saved: last_reply.txt, blocks\ mein $n block)" -ForegroundColor DarkGray
        return
    }
}
Write-Host "TIMEOUT: $TimeoutSec sec mein jawab nahi aaya" -ForegroundColor Yellow
