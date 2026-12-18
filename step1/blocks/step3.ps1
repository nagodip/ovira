# BRIDGE-TASK: grep-engine-imports
# RISK: low
# WHY: Earlier output was truncated; need real imports, file paths and entry points to write the PyInstaller spec.
$e = "C:/Users/hp/AI-Terminal-Bridge/engine"
$files = "bridge.py","loop.py","risk.py","run_block.py"
$ok = $true
foreach ($f in $files) {
    $p = "$e/$f"
    if (-not (Test-Path $p)) { "MISSING: $p"; $ok = $false; continue }
    "===== $f (lines: $((Get-Content $p).Count)) ====="
    Select-String -Path $p -Pattern '^\s*(import|from)\s|__file__|os\.path|Path\(|open\(|\.\./|bridge-ext|extension|step1|release|backup|PORT\s*=|HOST\s*=|TIMEOUT\s*=|argv|__main__' |
        ForEach-Object { "{0,4}: {1}" -f $_.LineNumber, $_.Line.Trim() }
}
if ($ok) { "BRIDGE-RESULT: OK" } else { "BRIDGE-RESULT: FAIL" }