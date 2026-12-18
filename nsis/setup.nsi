Unicode true
!include "MUI2.nsh"
!include "nsDialogs.nsh"
!include "LogicLib.nsh"
!define APPNAME "AI Terminal Bridge"
!define EXTID "hbkphdbamcchppfgmgodklnjchlaidoc"
!define UNKEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\AI-Terminal-Bridge"
!define ASSETS "${__FILEDIR__}\assets"

Name "${APPNAME}"
OutFile "${OUTDIR}\AI-Terminal-Bridge-Setup.exe"
InstallDir "$LOCALAPPDATA\Programs\AI-Terminal-Bridge"
RequestExecutionLevel user
SetCompressor /SOLID lzma
BrandingText "Oviora"

!define MUI_ICON "${ASSETS}\logo.ico"
!define MUI_UNICON "${ASSETS}\logo.ico"
!define MUI_ABORTWARNING
!define MUI_WELCOMEFINISHPAGE_BITMAP "${ASSETS}\welcome.bmp"
!define MUI_UNWELCOMEFINISHPAGE_BITMAP "${ASSETS}\welcome.bmp"
!define MUI_HEADERIMAGE
!define MUI_HEADERIMAGE_BITMAP "${ASSETS}\header.bmp"
!define MUI_HEADERIMAGE_UNBITMAP "${ASSETS}\header.bmp"
!define MUI_WELCOMEPAGE_TITLE "Welcome to ${APPNAME}"
!define MUI_WELCOMEPAGE_TEXT "${APPNAME} v${VERSION}$\r$\nby Oviora$\r$\n$\r$\nThis wizard installs the Bridge, adds the 'bridge' command to your terminal and helps you add the browser extension. No administrator rights needed.$\r$\n$\r$\nClick Next to continue."
!define MUI_FINISHPAGE_TITLE "All done"
!define MUI_FINISHPAGE_TEXT "${APPNAME} and its browser extension are ready.$\r$\n$\r$\nOpen a NEW terminal and type:  bridge"

Var SelName
Var SelExe
Var SelUrl
Var SelData
Var RadCount
Var Ypos
Var FoundExt
Var StatusLbl
Var CheckSkip
Var Dlg

!macro DeclBrowser N
  Var Path${N}
  Var Rad${N}
!macroend
!insertmacro DeclBrowser Brave
!insertmacro DeclBrowser Chrome
!insertmacro DeclBrowser Edge
!insertmacro DeclBrowser Opera
!insertmacro DeclBrowser Vivaldi

!insertmacro MUI_PAGE_WELCOME
!insertmacro MUI_PAGE_INSTFILES
Page custom ExtPickPage ExtPickLeave
Page custom ExtGuidePage ExtGuideLeave
!insertmacro MUI_PAGE_FINISH
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_LANGUAGE "English"

; ---------- helpers ----------
Function FindBrowser
  ; in: $0 = exe name, $1 = fallback path   out: $2 = path or ""
  StrCpy $2 ""
  SetRegView 64
  ReadRegStr $2 HKCU "Software\Microsoft\Windows\CurrentVersion\App Paths\$0" ""
  ${If} $2 == ""
    ReadRegStr $2 HKLM "Software\Microsoft\Windows\CurrentVersion\App Paths\$0" ""
  ${EndIf}
  SetRegView 32
  ${If} $2 == ""
    ReadRegStr $2 HKLM "Software\Microsoft\Windows\CurrentVersion\App Paths\$0" ""
  ${EndIf}
  ${If} $2 != ""
    ${IfNot} ${FileExists} "$2"
      StrCpy $2 ""
    ${EndIf}
  ${EndIf}
  ${If} $2 == ""
    ${If} ${FileExists} "$1"
      StrCpy $2 "$1"
    ${EndIf}
  ${EndIf}
FunctionEnd

Function CopyToClipboard
  ; in: $0 = text
  StrLen $1 $0
  IntOp $1 $1 + 1
  IntOp $1 $1 * 2
  System::Call 'kernel32::GlobalAlloc(i 0x42, p r1) p .r2'
  System::Call 'kernel32::GlobalLock(p r2) p .r3'
  System::Call 'kernel32::lstrcpyW(p r3, w r0)'
  System::Call 'kernel32::GlobalUnlock(p r2)'
  System::Call 'user32::OpenClipboard(p 0)'
  System::Call 'user32::EmptyClipboard()'
  System::Call 'user32::SetClipboardData(i 13, p r2)'
  System::Call 'user32::CloseClipboard()'
FunctionEnd

; per-browser "Copy link" handlers
!macro DefCopy N URL
  Function Copy${N}Link
    StrCpy $0 "${URL}"
    Call CopyToClipboard
  FunctionEnd
!macroend
!insertmacro DefCopy Brave "brave://extensions"
!insertmacro DefCopy Chrome "chrome://extensions"
!insertmacro DefCopy Edge "edge://extensions"
!insertmacro DefCopy Opera "opera://extensions"
!insertmacro DefCopy Vivaldi "vivaldi://extensions"

!macro DetectBrowser N EXE FALLBACK
  StrCpy $0 "${EXE}"
  StrCpy $1 "${FALLBACK}"
  Call FindBrowser
  StrCpy $Path${N} $2
!macroend

!macro AddRow N
  ${If} $Path${N} != ""
    StrCpy $R9 "$Ypos"
    StrCpy $R9 "$R9u"
    ${If} $RadCount == 0
      ${NSD_CreateFirstRadioButton} 0 $R9 60% 12u "${N}"
    ${Else}
      ${NSD_CreateRadioButton} 0 $R9 60% 12u "${N}"
    ${EndIf}
    Pop $Rad${N}
    ${If} $RadCount == 0
      ${NSD_Check} $Rad${N}
    ${EndIf}
    ${NSD_CreateButton} 64% $R9 36% 13u "Copy link"
    Pop $R8
    ${NSD_OnClick} $R8 Copy${N}Link
    IntOp $RadCount $RadCount + 1
    IntOp $Ypos $Ypos + 15
  ${EndIf}
!macroend

!macro PickSel N URL DATA
  ${If} $Path${N} != ""
    ${NSD_GetState} $Rad${N} $0
    ${If} $0 == ${BST_CHECKED}
      StrCpy $SelName "${N}"
      StrCpy $SelExe $Path${N}
      StrCpy $SelUrl "${URL}"
      StrCpy $SelData "${DATA}"
    ${EndIf}
  ${EndIf}
!macroend

Function OnCopyPath
  StrCpy $0 "$INSTDIR\bridge-ext"
  Call CopyToClipboard
FunctionEnd

Function OnCopyUrl
  StrCpy $0 "$SelUrl"
  Call CopyToClipboard
FunctionEnd

Function OnOpenBrowser
  StrCpy $0 "$SelUrl"
  Call CopyToClipboard
  ${If} $SelExe != ""
    Exec '"$SelExe" --new-window $SelUrl'
  ${EndIf}
FunctionEnd

; ---------- page: choose browser ----------
Function ExtPickPage
  !insertmacro DetectBrowser Brave "brave.exe" "$LOCALAPPDATA\BraveSoftware\Brave-Browser\Application\brave.exe"
  !insertmacro DetectBrowser Chrome "chrome.exe" "$PROGRAMFILES64\Google\Chrome\Application\chrome.exe"
  !insertmacro DetectBrowser Edge "msedge.exe" "$PROGRAMFILES32\Microsoft\Edge\Application\msedge.exe"
  !insertmacro DetectBrowser Opera "opera.exe" "$LOCALAPPDATA\Programs\Opera\opera.exe"
  !insertmacro DetectBrowser Vivaldi "vivaldi.exe" "$LOCALAPPDATA\Vivaldi\Application\vivaldi.exe"

  !insertmacro MUI_HEADER_TEXT "Browser extension" "Choose the browser where you want to add the Bridge extension."
  nsDialogs::Create 1018
  Pop $Dlg
  ${NSD_CreateLabel} 0 0 100% 10u "Step 1: choose your browser. Click 'Copy link' next to it:"
  Pop $0

  StrCpy $RadCount 0
  StrCpy $Ypos 12
  !insertmacro AddRow Brave
  !insertmacro AddRow Chrome
  !insertmacro AddRow Edge
  !insertmacro AddRow Opera
  !insertmacro AddRow Vivaldi

  StrCpy $R9 "$Ypos"
  StrCpy $R9 "$R9u"
  ${If} $RadCount == 0
    ${NSD_CreateLabel} 0 $R9 100% 24u "No supported browser was found. After Next, open your browser's extensions page manually and load the folder shown below."
    Pop $0
  ${Else}
    ${NSD_CreateLabel} 0 $R9 100% 24u "Step 2: open that browser, press Ctrl+L, paste the link (Ctrl+V) and press Enter. Or simply click Next: the browser opens and the link is copied for you."
    Pop $0
  ${EndIf}

  ${NSD_CreateLabel} 0 112u 100% 10u "Extension folder (you will paste this later):"
  Pop $0
  ${NSD_CreateText} 0 123u 62% 12u "$INSTDIR\bridge-ext"
  Pop $1
  SendMessage $1 0x00CF 1 0
  ${NSD_CreateButton} 64% 122u 36% 14u "Copy path"
  Pop $0
  ${NSD_OnClick} $0 OnCopyPath
  nsDialogs::Show
FunctionEnd

Function ExtPickLeave
  StrCpy $SelName ""
  StrCpy $SelExe ""
  StrCpy $SelUrl ""
  StrCpy $SelData ""
  !insertmacro PickSel Brave "brave://extensions" "$LOCALAPPDATA\BraveSoftware\Brave-Browser\User Data"
  !insertmacro PickSel Chrome "chrome://extensions" "$LOCALAPPDATA\Google\Chrome\User Data"
  !insertmacro PickSel Edge "edge://extensions" "$LOCALAPPDATA\Microsoft\Edge\User Data"
  !insertmacro PickSel Opera "opera://extensions" "$APPDATA\Opera Software\Opera Stable"
  !insertmacro PickSel Vivaldi "vivaldi://extensions" "$LOCALAPPDATA\Vivaldi\User Data"
  ${If} $SelName != ""
    StrCpy $0 "$SelUrl"
    Call CopyToClipboard
    Exec '"$SelExe" --new-window $SelUrl'
  ${EndIf}
FunctionEnd

; ---------- extension detection (no PowerShell: findstr, hidden) ----------
Function CheckPrefsIn
  ; in: $R2 = profile dir
  ${If} ${FileExists} "$R2\Preferences"
    nsExec::Exec 'findstr.exe /m /c:"${EXTID}" "$R2\Preferences"'
    Pop $R3
    ${If} $R3 == 0
      StrCpy $FoundExt 1
    ${EndIf}
  ${EndIf}
  ${If} ${FileExists} "$R2\Secure Preferences"
    nsExec::Exec 'findstr.exe /m /c:"${EXTID}" "$R2\Secure Preferences"'
    Pop $R3
    ${If} $R3 == 0
      StrCpy $FoundExt 1
    ${EndIf}
  ${EndIf}
FunctionEnd

Function CheckExt
  Push $R0
  Push $R1
  Push $R2
  Push $R3
  StrCpy $FoundExt 0
  ${If} $SelData != ""
    StrCpy $R2 "$SelData"
    Call CheckPrefsIn
    FindFirst $R0 $R1 "$SelData\*.*"
    ${While} $R1 != ""
      ${If} $R1 != "."
      ${AndIf} $R1 != ".."
        ${If} ${FileExists} "$SelData\$R1\*.*"
          StrCpy $R2 "$SelData\$R1"
          Call CheckPrefsIn
        ${EndIf}
      ${EndIf}
      FindNext $R0 $R1
    ${EndWhile}
    FindClose $R0
  ${EndIf}
  Pop $R3
  Pop $R2
  Pop $R1
  Pop $R0
FunctionEnd

; ---------- page: guide + wait until extension is added ----------
Function ExtGuidePage
  !insertmacro MUI_HEADER_TEXT "Add the extension" "Follow these steps in the browser window that just opened."
  nsDialogs::Create 1018
  Pop $Dlg
  ${NSD_CreateLabel} 0 0 100% 62u "1. If the extensions page is not open: press Ctrl+L, paste the link (Ctrl+V), press Enter. (Use 'Copy link' below.)$\r$\n2. Turn ON 'Developer mode' (switch at the top-right of the page).$\r$\n3. Click 'Load unpacked'.$\r$\n4. Click 'Copy path' below, paste it (Ctrl+V) into the folder box and click 'Select Folder'.$\r$\n5. This window detects the extension automatically and unlocks the Next button."
  Pop $0
  ${NSD_CreateButton} 0 66u 24% 14u "Copy link"
  Pop $0
  ${NSD_OnClick} $0 OnCopyUrl
  ${NSD_CreateButton} 25% 66u 24% 14u "Copy path"
  Pop $0
  ${NSD_OnClick} $0 OnCopyPath
  ${NSD_CreateButton} 50% 66u 26% 14u "Open browser"
  Pop $0
  ${NSD_OnClick} $0 OnOpenBrowser
  ${NSD_CreateButton} 77% 66u 23% 14u "Check again"
  Pop $0
  ${NSD_OnClick} $0 OnRecheck
  ${NSD_CreateLabel} 0 88u 100% 10u "Waiting for the extension..."
  Pop $StatusLbl
  ${NSD_CreateCheckbox} 0 104u 100% 10u "I will add the extension later (skip)"
  Pop $CheckSkip
  ${NSD_OnClick} $CheckSkip OnSkip

  ${If} $SelName == ""
    ${NSD_SetText} $StatusLbl "No browser was selected. You can add the extension manually later."
  ${Else}
    GetDlgItem $0 $HWNDPARENT 1
    EnableWindow $0 0
    GetFunctionAddress $0 OnTimer
    nsDialogs::CreateTimer $0 2000
  ${EndIf}
  nsDialogs::Show
FunctionEnd

Function OnRecheck
  Call CheckExt
  ${If} $FoundExt == 1
    Call MarkFound
  ${Else}
    ${NSD_SetText} $StatusLbl "Not detected yet. The browser saves it after a few seconds. Try again."
  ${EndIf}
FunctionEnd

Function OnTimer
  Call CheckExt
  ${If} $FoundExt == 1
    Call MarkFound
  ${EndIf}
FunctionEnd

Function MarkFound
  GetFunctionAddress $0 OnTimer
  nsDialogs::KillTimer $0
  ${NSD_SetText} $StatusLbl "Extension detected. Click Next to finish."
  GetDlgItem $0 $HWNDPARENT 1
  EnableWindow $0 1
FunctionEnd

Function OnSkip
  ${NSD_GetState} $CheckSkip $0
  GetDlgItem $1 $HWNDPARENT 1
  ${If} $0 == ${BST_CHECKED}
    EnableWindow $1 1
  ${ElseIf} $FoundExt != 1
    EnableWindow $1 0
  ${EndIf}
FunctionEnd

Function ExtGuideLeave
  GetFunctionAddress $0 OnTimer
  nsDialogs::KillTimer $0
FunctionEnd

; ---------- install ----------
Section "Install"
  SetShellVarContext current
  SetOutPath "$INSTDIR"
  File /r /x "*.bak" /x "Demos" "${BUNDLE}\*.*"
  File "${PATHTOOL}"

  nsExec::ExecToLog 'powershell.exe -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "$INSTDIR\pathtool.ps1" -Action Add -Dir "$INSTDIR"'
  Pop $0
  System::Call 'user32::SendMessageTimeoutW(p 0xffff, i 0x1A, p 0, t "Environment", i 0, i 5000, *p .r0)'

  CreateDirectory "$SMPROGRAMS\${APPNAME}"
  CreateShortCut "$SMPROGRAMS\${APPNAME}\${APPNAME}.lnk" "$INSTDIR\bridge.cmd" "" "$INSTDIR\AI-Terminal-Bridge.exe" 0
  CreateShortCut "$SMPROGRAMS\${APPNAME}\${APPNAME} - Extension folder.lnk" "$INSTDIR\bridge-ext"

  WriteUninstaller "$INSTDIR\Uninstall.exe"
  WriteRegStr HKCU "${UNKEY}" "DisplayName" "${APPNAME}"
  WriteRegStr HKCU "${UNKEY}" "DisplayVersion" "${VERSION}"
  WriteRegStr HKCU "${UNKEY}" "Publisher" "Oviora"
  WriteRegStr HKCU "${UNKEY}" "DisplayIcon" "$INSTDIR\AI-Terminal-Bridge.exe"
  WriteRegStr HKCU "${UNKEY}" "UninstallString" '"$INSTDIR\Uninstall.exe"'
  WriteRegDWORD HKCU "${UNKEY}" "NoModify" 1
  WriteRegDWORD HKCU "${UNKEY}" "NoRepair" 1
SectionEnd

Section "Uninstall"
  SetShellVarContext current
  nsExec::ExecToLog 'powershell.exe -NoProfile -WindowStyle Hidden -ExecutionPolicy Bypass -File "$INSTDIR\pathtool.ps1" -Action Remove -Dir "$INSTDIR"'
  Pop $0
  System::Call 'user32::SendMessageTimeoutW(p 0xffff, i 0x1A, p 0, t "Environment", i 0, i 5000, *p .r0)'
  RMDir /r "$SMPROGRAMS\${APPNAME}"
  SetOutPath "$TEMP"
  RMDir /r "$INSTDIR"
  DeleteRegKey HKCU "${UNKEY}"
SectionEnd
