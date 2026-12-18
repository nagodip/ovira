# say.ps1 - usage: .\say.ps1 "your message"
param([Parameter(Mandatory=$true)][string]$Text)
$body = [Text.Encoding]::UTF8.GetBytes((@{ text = $Text } | ConvertTo-Json))
Invoke-RestMethod -Uri "http://127.0.0.1:8765/say" -Method Post `
  -Headers @{ "X-Bridge-Token" = "step1-token" } `
  -ContentType "application/json; charset=utf-8" -Body $body
