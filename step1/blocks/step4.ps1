# BRIDGE-TASK: inspect-frozen-and-existing-build
# RISK: low
# WHY: loop.py already has frozen-mode path logic; need its exact lines plus any existing exe/spec before building.
$r = "C:/Users/hp/AI-Terminal-Bridge"
$e = "$r/engine"
"===== loop.py 1-20 ====="
(Get-Content "$e/loop.py" -TotalCount 20) | ForEach-Object { $_ }
"===== loop.py 55-72 ====="
(Get-Content "$e/loop.py" | Select-Object -Skip 54) | ForEach-Object { $_ }
"===== bridge.py 1-12 ====="
(Get-Content "$e/bridge.py" -TotalCount 12) | ForEach-Object { $_ }
"===== bridge.py 90-100 ====="
(Get-Content "$e/bridge.py" | Select-Object -Skip 89 -First 11) | ForEach-Object { $_ }
"===== existing exe/spec (no .venv) ====="
$found = Get-ChildItem $r -Recurse -Include *.exe,*.spec -File -ErrorAction SilentlyContinue |
    Where-Object { $_.FullName -notmatch '\\\.venv\\' }
if ($found) { $found | ForEach-Object { "{0,10}  {1}  {2}" -f $_.Length, $_.LastWriteTime, $_.FullName } } else { "none" }
"===== release folder ====="
Get-ChildItem "$r/release" -Recurse -File -ErrorAction SilentlyContinue | ForEach-Object { "{0,10}  {1}" -f $_.Length, $_.FullName }
if (Test-Path "$e/loop.py") { "BRIDGE-RESULT: OK" } else { "BRIDGE-RESULT: FAIL" }