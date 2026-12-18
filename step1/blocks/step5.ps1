# BRIDGE-TASK: smoke-test-exe
# RISK: low
# WHY: A single exe already exists in release; verify it really starts and listens on port 8765 by running a temp copy.
$r = "C:/Users/hp/AI-Terminal-Bridge"
$src = "$r/release/AI-Terminal-Bridge.exe"
$dir = "$r/build_tmp/smoke"
New-Item -ItemType Directory -Force $dir | Out-Null
Copy-Item $src "$dir/AI-Terminal-Bridge.exe" -Force
$out = "$dir/out.txt"; $err = "$dir/err.txt"
Remove-Item $out,$err -ErrorAction SilentlyContinue
$p = Start-Process "$dir/AI-Terminal-Bridge.exe" -WorkingDirectory $dir -WindowStyle Hidden -PassThru -RedirectStandardOutput $out -RedirectStandardError $err
$open = $false
try {
    for ($i = 0; $i -lt 10 -and -not $open; $i++) {
        Start-Sleep -Seconds 1
        if ($p.HasExited) { break }
        try { $c = New-Object System.Net.Sockets.TcpClient; $c.Connect("127.0.0.1", 8765); $open = $c.Connected; $c.Close() } catch {}
    }
    "EXITED: $($p.HasExited)"
    if ($p.HasExited) { "EXITCODE: $($p.ExitCode)" }
    "PORT 8765 OPEN: $open"
} finally {
    if (-not $p.HasExited) { Stop-Process -Id $p.Id -Force }
}
"----- STDOUT -----"; if (Test-Path $out) { Get-Content $out -Raw }
"----- STDERR -----"; if (Test-Path $err) { Get-Content $err -Raw }
if ($open) { "BRIDGE-RESULT: OK" } else { "BRIDGE-RESULT: FAIL" }