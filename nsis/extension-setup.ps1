Add-Type -AssemblyName System.Windows.Forms, System.Drawing
$root = $PSScriptRoot
if (-not $root) { $root = (Get-Location).Path }
$ext = Join-Path $root 'bridge-ext'
if (-not (Test-Path $ext)) { $alt = Join-Path (Split-Path $root) 'bridge-ext'; if (Test-Path $alt) { $ext = $alt; $root = Split-Path $root } }

function Norm($p) { return ([string]$p).Replace('/', '\').TrimEnd('\').ToLower() }

function Get-ExtId {
  $roots = @("$env:LOCALAPPDATA\BraveSoftware\Brave-Browser\User Data", "$env:LOCALAPPDATA\Google\Chrome\User Data", "$env:LOCALAPPDATA\Microsoft\Edge\User Data")
  foreach ($r in $roots) {
    if (-not (Test-Path $r)) { continue }
    foreach ($prof in (Get-ChildItem $r -Directory -ErrorAction SilentlyContinue)) {
      foreach ($fn in @('Secure Preferences', 'Preferences')) {
        $file = Join-Path $prof.FullName $fn
        if (-not (Test-Path $file)) { continue }
        try {
          $j = Get-Content $file -Raw -ErrorAction Stop | ConvertFrom-Json
          if (-not $j.extensions.settings) { continue }
          foreach ($e in $j.extensions.settings.PSObject.Properties) {
            if ($e.Value.path -and ((Norm $e.Value.path) -eq (Norm $ext))) { return $e.Name }
          }
        } catch { }
      }
    }
  }
  return $null
}

function Patch-Bridge($id) {
  $files = Get-ChildItem $root -Recurse -Filter bridge.py -ErrorAction SilentlyContinue | Where-Object { $_.FullName -notmatch '\\(\.venv|backup|release|build_tmp)\\' }
  if (-not $files) { return 'FAIL: bridge.py nahi mili' }
  $msg = @()
  foreach ($f in $files) {
    $txt = [IO.File]::ReadAllText($f.FullName)
    $new = 'EXT_ORIGIN = "chrome-extension://' + $id + '"'
    $out = [regex]::Replace($txt, 'EXT_ORIGIN\s*=\s*"[^"]*"', $new)
    if ($out -ne $txt) { [IO.File]::WriteAllText($f.FullName, $out, (New-Object Text.UTF8Encoding($false))); $msg += 'patched: ' + $f.FullName }
  }
  if ($msg) { return ('OK: ' + ($msg -join '; ') + ' (bridge restart karo)') }
  return 'OK: bridge.py mein ID pehle se sahi hai'
}

$steps = @(
  @{ T='Step 1/4: Extensions page kholo';
     B='Neeche ka button dabao. Brave mein extensions page khulega.';
     Btn='Brave extensions kholo';
     Act={ $b = @("$env:ProgramFiles\BraveSoftware\Brave-Browser\Application\brave.exe","${env:ProgramFiles(x86)}\BraveSoftware\Brave-Browser\Application\brave.exe","$env:LOCALAPPDATA\BraveSoftware\Brave-Browser\Application\brave.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1
           if ($b) { Start-Process $b 'brave://extensions' } else { try { Start-Process chrome.exe 'chrome://extensions' } catch { Start-Process msedge.exe 'edge://extensions' } } } },
  @{ T='Step 2/4: Developer mode ON karo';
     B='Page ke upar-right mein "Developer mode" ka switch ON karo.'; Btn=$null; Act=$null },
  @{ T='Step 3/4: Extension folder chuno';
     B="'Load unpacked' dabao. Jo box khule usme folder ka path paste karo (Ctrl+V) aur Select Folder dabao.`n`nPath:`n$ext";
     Btn='Path copy karo'; Act={ Set-Clipboard $ext } },
  @{ T='Step 4/4: Test';
     B='Pehle "bridge" chalu karo (doosri window mein), phir Test dabao. Ye extension ID khud dhundhke bridge.py theek kar dega.';
     Btn='Test chalao'; Act='TEST' }
)

function Run-Test {
  $r = @()
  $id = Get-ExtId
  if (-not $id) {
    [Windows.Forms.MessageBox]::Show('FAIL: extension load nahi dikhi. Step 3 dobara karo, phir Test.', 'Test result') | Out-Null
    return
  }
  $r += "OK: extension load hai (ID: $id)"
  $r += (Patch-Bridge $id)
  try {
    $h = @{ Origin = "chrome-extension://$id"; 'X-Bridge-Token' = 'step1-token' }
    $c = (Invoke-WebRequest 'http://127.0.0.1:8765/' -Headers $h -UseBasicParsing -ErrorAction Stop).StatusCode
    $r += "OK: bridge server jawab de raha hai ($c)"
  } catch {
    $code = $null
    if ($_.Exception.Response) { $code = [int]$_.Exception.Response.StatusCode }
    if ($code -eq 403) { $r += 'FAIL: server ne Origin reject kiya. Bridge restart karo, phir Test.' }
    elseif ($code)     { $r += "OK: server ne Origin accept kiya (status $code)" }
    else               { $r += 'FAIL: bridge chalu nahi (127.0.0.1:8765)' }
  }
  [Windows.Forms.MessageBox]::Show(($r -join "`n") + "`n`nAakhri check: claude.ai kholo, 'Bridge: on' badge dikhna chahiye.", 'Test result') | Out-Null
}

$f = New-Object Windows.Forms.Form -Property @{ Text='AI Terminal Bridge: Extension Setup'; Size='520,340'; StartPosition='CenterScreen' }
$t = New-Object Windows.Forms.Label -Property @{ Location='20,15'; Size='470,30'; Font='Segoe UI,13,style=Bold' }
$b = New-Object Windows.Forms.Label -Property @{ Location='20,55'; Size='470,130'; Font='Segoe UI,10' }
$a = New-Object Windows.Forms.Button -Property @{ Location='20,195'; Size='200,32' }
$n = New-Object Windows.Forms.Button -Property @{ Location='400,255'; Size='90,32'; Text='Aage' }
$p = New-Object Windows.Forms.Button -Property @{ Location='300,255'; Size='90,32'; Text='Peeche' }
$f.Controls.AddRange(@($t, $b, $a, $n, $p))
$script:i = 0
function Show-Step {
  $s = $steps[$script:i]; $t.Text = $s.T; $b.Text = $s.B
  $a.Visible = [bool]$s.Btn; $a.Text = $s.Btn
  $p.Enabled = $script:i -gt 0
  $n.Text = if ($script:i -eq $steps.Count - 1) { 'Finish' } else { 'Aage' }
}
$a.Add_Click({ $x = $steps[$script:i].Act; if ($x -eq 'TEST') { Run-Test } elseif ($x) { & $x } })
$n.Add_Click({ if ($script:i -eq $steps.Count - 1) { $f.Close() } else { $script:i++; Show-Step } })
$p.Add_Click({ $script:i--; Show-Step })
Show-Step
[void]$f.ShowDialog()