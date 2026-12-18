# build-installer.ps1 - AI Terminal Bridge: dist\bundle ko ek Setup.exe mein pack karta hai (Inno Setup 6).
# Pehle collect-deps.ps1 chalao (dist\bundle banne ke liye), phir:
#   powershell -ExecutionPolicy Bypass -File .\build-installer.ps1
# Kya karta hai:
#   1. Extension ki fixed key banata/reuse karta hai -> manifest.json mein "key" daalta hai -> extension ID hamesha same.
#   2. Inno Setup script (build_tmp\setup.iss) likhta hai: per-user install (admin nahi chahiye) + user PATH set/remove.
#   3. ISCC.exe se dist\AI-Terminal-Bridge-Setup.exe compile karta hai.
param(
    [string]$Bundle  = "$PSScriptRoot\dist\bundle",
    [string]$OutDir  = "$PSScriptRoot\dist",
    [string]$Version = "1.0.0",
    [string]$Iscc    = ""
)
$ErrorActionPreference = "Stop"
$ws = $PSScriptRoot
function Step($m) { Write-Host "==> $m" -ForegroundColor Cyan }

# ---------- DER helpers (RSA public key -> SubjectPublicKeyInfo) ----------
function Join-Bytes([byte[][]]$parts) {
    $ms = New-Object System.IO.MemoryStream
    foreach ($p in $parts) { $ms.Write($p, 0, $p.Length) }
    return ,$ms.ToArray()
}
function DerLen([int]$n) {
    if ($n -lt 128)   { return ,[byte[]]@([byte]$n) }
    if ($n -lt 256)   { return ,[byte[]]@(0x81, [byte]$n) }
    return ,[byte[]]@(0x82, [byte]($n -shr 8), [byte]($n -band 255))
}
function DerWrap([byte]$tag, [byte[]]$content) {
    $l = DerLen $content.Length
    return ,(Join-Bytes @(([byte[]]@($tag)), $l, $content))
}
function DerInt([byte[]]$b) {
    $i = 0
    while ($i -lt ($b.Length - 1) -and $b[$i] -eq 0) { $i++ }
    $v = $b[$i..($b.Length - 1)]
    if ($v[0] -ge 0x80) { $v = @([byte]0) + $v }
    return ,(DerWrap 0x02 ([byte[]]$v))
}
function Get-Spki($rsa) {
    $p = $rsa.ExportParameters($false)
    $seq  = DerWrap 0x30 (Join-Bytes @((DerInt $p.Modulus), (DerInt $p.Exponent)))
    $bits = DerWrap 0x03 (Join-Bytes @(([byte[]]@(0)), $seq))
    $alg  = [byte[]]@(0x30,0x0D,0x06,0x09,0x2A,0x86,0x48,0x86,0xF7,0x0D,0x01,0x01,0x01,0x05,0x00)
    return ,(DerWrap 0x30 (Join-Bytes @($alg, $bits)))
}
function Get-ExtId([byte[]]$spki) {
    $h = [System.Security.Cryptography.SHA256]::Create().ComputeHash($spki)
    $sb = New-Object System.Text.StringBuilder
    for ($i = 0; $i -lt 16; $i++) {
        [void]$sb.Append([char](97 + ($h[$i] -shr 4)))
        [void]$sb.Append([char](97 + ($h[$i] -band 15)))
    }
    return $sb.ToString()
}

try {
    if (-not (Test-Path "$Bundle\AI-Terminal-Bridge.exe")) { throw "Bundle nahi mila: $Bundle  (pehle collect-deps.ps1 chalao)" }
    New-Item -ItemType Directory -Force "$ws\build_tmp" | Out-Null
    New-Item -ItemType Directory -Force $OutDir | Out-Null

    # ---------- 1. Extension fixed key ----------
    Step "Extension ki fixed key (manifest.json)"
    $mf = "$Bundle\bridge-ext\manifest.json"
    if (-not (Test-Path $mf)) { throw "manifest.json nahi mila: $mf" }
    $json = Get-Content $mf -Raw -Encoding UTF8 | ConvertFrom-Json

    if ($json.PSObject.Properties.Name -contains "key" -and $json.key) {
        "manifest mein pehle se key hai, wahi use ho rahi hai"
        $spki = [Convert]::FromBase64String($json.key)
    } else {
        $keyFile = "$ws\build_tmp\ext-key.xml"
        $rsa = New-Object System.Security.Cryptography.RSACryptoServiceProvider(2048)
        if (Test-Path $keyFile) {
            $rsa.FromXmlString((Get-Content $keyFile -Raw))
            "purani key reuse (ext-key.xml)"
        } else {
            Set-Content $keyFile $rsa.ToXmlString($true) -Encoding ASCII
            "nayi key bani: $keyFile  (ise backup rakho, kho gayi to extension ID badal jayegi)"
        }
        $spki = Get-Spki $rsa
        $json | Add-Member -NotePropertyName key -NotePropertyValue ([Convert]::ToBase64String($spki)) -Force
        $text = $json | ConvertTo-Json -Depth 32
        [System.IO.File]::WriteAllText($mf, $text, (New-Object System.Text.UTF8Encoding($false)))
    }
    $extId = Get-ExtId $spki
    Set-Content "$OutDir\extension-id.txt" $extId -Encoding ASCII
    Set-Content "$Bundle\extension-id.txt" $extId -Encoding ASCII   # bridge exe isi se allowed origin padhta hai
    "Extension ID: $extId"

    # ---------- 2. Inno Setup script ----------
    Step "Inno Setup script likh raha hoon"
    $iss = @'
#define AppName "AI Terminal Bridge"
#define AppExe  "AI-Terminal-Bridge.exe"

[Setup]
AppId={{B7C4E0A2-5D3F-4B7A-9E21-7A6F0C1D8E55}
AppName={#AppName}
AppVersion={#AppVer}
AppPublisher=Oviora
DefaultDirName={localappdata}\Programs\AI-Terminal-Bridge
DefaultGroupName={#AppName}
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
ChangesEnvironment=yes
OutputDir={#OutDir}
OutputBaseFilename=AI-Terminal-Bridge-Setup
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
UninstallDisplayName={#AppName}
UninstallDisplayIcon={app}\{#AppExe}

[Files]
Source: "{#BundleDir}\*"; DestDir: "{app}"; Flags: recursesubdirs createallsubdirs ignoreversion

[Icons]
Name: "{autoprograms}\{#AppName}"; Filename: "{app}\bridge.cmd"; WorkingDir: "{app}"
Name: "{autoprograms}\{#AppName} - Extension folder"; Filename: "{app}\bridge-ext"

[Registry]
; user PATH mein install folder (duplicate nahi hota)
Root: HKCU; Subkey: "Environment"; ValueType: expandsz; ValueName: "Path"; ValueData: "{olddata};{app}"; Check: NeedsAddPath(ExpandConstant('{app}'))

[Run]
Filename: "{app}\bridge-ext"; Description: "Extension folder kholo (Chrome mein Load unpacked ke liye)"; Flags: postinstall shellexec skipifsilent unchecked

[Code]
function NeedsAddPath(Param: string): Boolean;
var
  OrigPath: string;
begin
  if not RegQueryStringValue(HKEY_CURRENT_USER, 'Environment', 'Path', OrigPath) then
    OrigPath := '';
  Result := Pos(';' + Lowercase(Param) + ';', ';' + Lowercase(OrigPath) + ';') = 0;
end;

procedure RemoveFromPath(Dir: string);
var
  OrigPath, P, NewPath: string;
  I: Integer;
begin
  if not RegQueryStringValue(HKEY_CURRENT_USER, 'Environment', 'Path', OrigPath) then Exit;
  P := ';' + OrigPath + ';';
  I := Pos(';' + Lowercase(Dir) + ';', Lowercase(P));
  while I > 0 do
  begin
    Delete(P, I, Length(Dir) + 1);
    I := Pos(';' + Lowercase(Dir) + ';', Lowercase(P));
  end;
  NewPath := P;
  if (Length(NewPath) > 0) and (NewPath[1] = ';') then Delete(NewPath, 1, 1);
  if (Length(NewPath) > 0) and (NewPath[Length(NewPath)] = ';') then Delete(NewPath, Length(NewPath), 1);
  RegWriteExpandStringValue(HKEY_CURRENT_USER, 'Environment', 'Path', NewPath);
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
begin
  if CurUninstallStep = usPostUninstall then
    RemoveFromPath(ExpandConstant('{app}'));
end;
'@
    $issFile = "$ws\build_tmp\setup.iss"
    Set-Content $issFile $iss -Encoding UTF8

    # ---------- 3. Compile ----------
    Step "ISCC.exe dhoondh raha hoon"
    if (-not $Iscc) {
        $cands = @(
            "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe",
            "$env:ProgramFiles\Inno Setup 6\ISCC.exe",
            "$env:LOCALAPPDATA\Programs\Inno Setup 6\ISCC.exe"
        )
        $Iscc = $cands | Where-Object { $_ -and (Test-Path $_) } | Select-Object -First 1
        if (-not $Iscc) {
            $cmd = Get-Command ISCC.exe -ErrorAction SilentlyContinue
            if ($cmd) { $Iscc = $cmd.Source }
        }
    }
    if (-not $Iscc -or -not (Test-Path $Iscc)) {
        throw "Inno Setup 6 nahi mila. Install karo (jrsoftware.org) ya -Iscc 'path\ISCC.exe' do. Script ready hai: $issFile"
    }
    "ISCC: $Iscc"

    Step "Setup.exe compile ho raha hai (thoda time lagega)"
    & $Iscc "/DAppVer=$Version" "/DBundleDir=$Bundle" "/DOutDir=$OutDir" $issFile
    if ($LASTEXITCODE -ne 0) { throw "ISCC fail ($LASTEXITCODE)" }

    $setup = "$OutDir\AI-Terminal-Bridge-Setup.exe"
    if (-not (Test-Path $setup)) { throw "Setup.exe nahi bana" }
    $mb = [math]::Round((Get-Item $setup).Length / 1MB, 1)
    Write-Host "`nSETUP READY: $setup  ($mb MB)" -ForegroundColor Green
    "EXTENSION ID: $extId"
    "BRIDGE-RESULT: OK"
} catch {
    Write-Host "ERROR: $($_.Exception.Message)" -ForegroundColor Red
    "BRIDGE-RESULT: FAIL"
    exit 1
}
