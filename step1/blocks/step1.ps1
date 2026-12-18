# BRIDGE-TASK: list-engine-dir
# RISK: low
# WHY: Goal is just the engine folder prompt, so list its real contents (excluding .venv) to see what is there.
$p = "C:/Users/hp/AI-Terminal-Bridge/engine"
if (Test-Path $p) {
    "Files in engine (excluding .venv):"
    Get-ChildItem $p -Force | Where-Object { $_.Name -ne ".venv" } | ForEach-Object {
        "{0,-8} {1,10}  {2}  {3}" -f $_.Mode, $(if ($_.PSIsContainer) { "<DIR>" } else { $_.Length }), $_.LastWriteTime, $_.Name
    }
    "BRIDGE-RESULT: OK"
} else {
    "engine folder not found at $p"
    "BRIDGE-RESULT: FAIL"
}