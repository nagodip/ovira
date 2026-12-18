# BRIDGE-TASK: read-engine-sources
# RISK: low
# WHY: Need real entry point, imports and file paths in engine to build a single exe.
$r = "C:/Users/hp/AI-Terminal-Bridge"
$files = @("$r/bridge.cmd","$r/bootstrap.ps1","$r/engine/bridge.py","$r/engine/loop.py","$r/engine/risk.py","$r/engine/run_block.py")
$ok = $true
foreach ($f in $files) {
    if (Test-Path $f) {
        "===== $f ====="
        Get-Content $f -Raw
    } else { "MISSING: $f"; $ok = $false }
}
"===== PyInstaller ====="
try { py -3.10 -c "import importlib.metadata as m;print(m.version('pyinstaller'))" 2>&1 } catch { "pyinstaller not installed" }
"===== pip list (user) ====="
py -3.10 -m pip list --user 2>&1
if ($ok) { "BRIDGE-RESULT: OK" } else { "BRIDGE-RESULT: FAIL" }