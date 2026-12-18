# collect-deps.ps1 - AI Terminal Bridge: saari dependencies ek folder (dist\bundle) mein collect karta hai.
# Internet ki zaroorat nahi: local Python 3.10 se hi minimal runtime + packages copy hote hain.
# Run: workspace (C:\Users\hp\AI-Terminal-Bridge) mein rakho, phir:  powershell -ExecutionPolicy Bypass -File .\collect-deps.ps1
param(
    [string[]]$Packages = @("pyttsx3", "comtypes", "pywin32", "pypiwin32", "pywin32-ctypes"),
    [string]$Out = "$PSScriptRoot\dist\bundle"
)
$ErrorActionPreference = "Stop"
$ws = $PSScriptRoot
function Step($m) { Write-Host "==> $m" -ForegroundColor Cyan }
function Rc($args_) { & robocopy @args_ /NFL /NDL /NJH /NJS /NP | Out-Null; if ($LASTEXITCODE -ge 8) { throw "robocopy failed ($LASTEXITCODE)" } }

try {
    Step "Python 3.10 dhoondh raha hoon"
    $base = (py -3.10 -c "import sys;print(sys.base_prefix)").Trim()
    if (-not (Test-Path "$base\python.exe")) { throw "Python 3.10 nahi mila: $base" }
    "base: $base"

    if (Test-Path $Out) { Remove-Item $Out -Recurse -Force }
    $rt = "$Out\runtime"
    New-Item -ItemType Directory -Force "$rt\Lib\site-packages" | Out-Null

    Step "Minimal Python runtime (exe + dll + stdlib, bina test/idle/tkinter)"
    Get-ChildItem $base -File | Where-Object { $_.Name -match '^(python|pythonw|python3|python310|vcruntime140.*|LICENSE)\.' } |
        ForEach-Object { Copy-Item $_.FullName $rt -Force }
    Rc @("$base\DLLs", "$rt\DLLs", "/E")
    Rc @("$base\Lib", "$rt\Lib", "/E", "/XD", "site-packages", "test", "tests", "idlelib", "tkinter", "turtledemo", "lib2to3", "ensurepip", "__pycache__")

    Step "Packages copy (RECORD ke hisaab se): $($Packages -join ', ')"
    $helper = "$ws\build_tmp\copy_pkgs.py"
    New-Item -ItemType Directory -Force "$ws\build_tmp" | Out-Null
    @'
import sys, os, shutil, importlib.metadata as md
dst = sys.argv[1]
bad = 0
for name in sys.argv[2:]:
    try:
        d = md.distribution(name)
    except Exception as e:
        print("MISSING:", name); bad += 1; continue
    n = 0
    for f in (d.files or []):
        s = str(f)
        if s.startswith("..") or "__pycache__" in s: continue
        src = d.locate_file(f)
        if not os.path.isfile(src): continue
        t = os.path.join(dst, s)
        os.makedirs(os.path.dirname(t), exist_ok=True)
        shutil.copy2(src, t); n += 1
    print("%s %s: %d files" % (name, d.version, n))
sys.exit(1 if bad else 0)
'@ | Set-Content $helper -Encoding UTF8
    & py -3.10 $helper "$rt\Lib\site-packages" @Packages
    if ($LASTEXITCODE -ne 0) { throw "kuch packages nahi mile (upar MISSING dekho)" }

    Step "Engine exe, extension, step1 copy"
    $exe = "$ws\release\AI-Terminal-Bridge.exe"
    if (-not (Test-Path $exe)) { throw "engine exe nahi mila: $exe" }
    Copy-Item $exe $Out -Force
    Rc @("$ws\bridge-ext", "$Out\bridge-ext", "/E")
    New-Item -ItemType Directory -Force "$Out\step1" | Out-Null
    if (Test-Path "$ws\step1\say.ps1") { Copy-Item "$ws\step1\say.ps1" "$Out\step1" -Force }

    Step "py.cmd shim (py -3.10 ko bundled python par bhejta hai) + bridge.cmd"
    @'
@echo off
setlocal
set "A=%*"
if "%~1"=="-3.10" set "A=%A:*-3.10 =%"
if "%~1"=="-3.10" if "%~2"=="" set "A=-V"
"%~dp0runtime\python.exe" %A%
exit /b %ERRORLEVEL%
'@ | Set-Content "$Out\py.cmd" -Encoding ASCII
    @'
@echo off
set "PATH=%~dp0;%PATH%"
cd /d "%~dp0"
"%~dp0AI-Terminal-Bridge.exe" %*
'@ | Set-Content "$Out\bridge.cmd" -Encoding ASCII

    Step "Verify"
    & "$rt\python.exe" -c "import sys,pyttsx3,win32com.client;print('runtime OK', sys.version.split()[0])"
    if ($LASTEXITCODE -ne 0) { throw "bundled python imports fail" }
    cmd /c "`"$Out\py.cmd`" -3.10 -c `"print('py shim OK')`""
    if ($LASTEXITCODE -ne 0) { throw "py.cmd shim fail" }

    $mb = [math]::Round((Get-ChildItem $Out -Recurse -File | Measure-Object Length -Sum).Sum / 1MB, 1)
    Write-Host "`nBUNDLE READY: $Out  ($mb MB)" -ForegroundColor Green
    "BRIDGE-RESULT: OK"
} catch {
    Write-Host "ERROR: $($_.Exception.Message)" -ForegroundColor Red
    "BRIDGE-RESULT: FAIL"
    exit 1
}
