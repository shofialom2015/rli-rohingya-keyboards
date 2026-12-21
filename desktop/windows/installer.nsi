; RLI Rohingya Phonetic for Windows - installer
; Designed and built by Shofi Alom, Founder of the Rohingya Language Institute.
; Silent install: Setup.exe /S   (used by the Microsoft Store and winget)
; Signing: makensis -DSIGN="<command>" signs the uninstaller and the installer itself with "<command> <file>"
;          (see sign/README-SIGNING.md). The keyboard files and the Settings app are signed before this runs.
Unicode true
ManifestDPIAware true
!include "x64.nsh"
!include "LogicLib.nsh"
!include "FileFunc.nsh"
!include "WinMessages.nsh"
!define NAME "RLI Rohingya Phonetic"
!define VERSION "2.0.0"
!define PUBLISHER "Rohingya Language Institute"
!define UNKEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\RLIRohingyaPhonetic"
!define CFGKEY "Software\Rohingya Language Institute\RLI Rohingya Phonetic"
; Font: Google's Noto Sans Hanifi Rohingya 2.102, unchanged (OFL), so text matches Google Docs and Android.
!define FONTREG "Software\Microsoft\Windows NT\CurrentVersion\Fonts"
!define FONT1 "NotoSansHanifiRohingya-Regular.ttf"
!define FONT1NAME "Noto Sans Hanifi Rohingya (TrueType)"
!define FONT2 "NotoSansHanifiRohingya-Bold.ttf"
!define FONT2NAME "Noto Sans Hanifi Rohingya Bold (TrueType)"
!define OLDFONT "RohingyaKeyboardRLI-Regular.ttf"
!define OLDFONTNAME "Rohingya Keyboard RLI (TrueType)"
!define SETTINGS "RLIRohingyaPhoneticSettings.exe"
!define SITE "https://www.rohingyalanguageinstitute.org"
Name "${NAME}"
OutFile "out\RLI-Rohingya-Phonetic-${VERSION}-Windows-Setup.exe"
InstallDir "$PROGRAMFILES64\Rohingya Language Institute\RLI Rohingya Phonetic"
InstallDirRegKey HKLM "${UNKEY}" "InstallLocation"
RequestExecutionLevel admin
SetCompressor /SOLID lzma
VIProductVersion "${VERSION}.0"
VIAddVersionKey "ProductName" "${NAME}"
VIAddVersionKey "CompanyName" "${PUBLISHER}"
VIAddVersionKey "LegalCopyright" "Designed and built by Shofi Alom"
VIAddVersionKey "FileDescription" "${NAME} Setup"
VIAddVersionKey "FileVersion" "${VERSION}"
VIAddVersionKey "ProductVersion" "${VERSION}"
!ifdef SIGN
  !uninstfinalize '${SIGN} "%1"' = 0
  !finalize '${SIGN} "%1"' = 0
!endif

; ---- Wizard pages (Modern UI with the RLI Rohingya Phonetic logo) ----
!include "MUI2.nsh"
!define MUI_ICON "rli.ico"
!define MUI_UNICON "rli.ico"
!define MUI_ABORTWARNING
!define MUI_WELCOMEFINISHPAGE_BITMAP "art\welcome.bmp"
!define MUI_UNWELCOMEFINISHPAGE_BITMAP "art\welcome.bmp"
!define MUI_HEADERIMAGE
!define MUI_HEADERIMAGE_RIGHT
!define MUI_HEADERIMAGE_BITMAP "art\header.bmp"
!define MUI_HEADERIMAGE_UNBITMAP "art\header.bmp"

!define MUI_WELCOMEPAGE_TITLE "Welcome to ${NAME} Setup"
!define MUI_WELCOMEPAGE_TEXT "Rohingya Keyboard by RLI.$\r$\n$\r$\nSetup will install the Rohingya Script keyboard with the standard layout published by the Rohingya Language Institute: a phonetic layout based on the US key positions, with Sakin added automatically at the end of a word.$\r$\n$\r$\nIt adds the language Rohingya to Windows. Nothing you type is stored or sent.$\r$\n$\r$\nDesigned and built by Shofi Alom.$\r$\n$\r$\nClick Next to continue."
!insertmacro MUI_PAGE_WELCOME
!define MUI_PAGE_HEADER_TEXT "Important information"
!define MUI_PAGE_HEADER_SUBTEXT "Please read the following before installing ${NAME}."
!define MUI_LICENSEPAGE_TEXT_TOP "About the keyboard, privacy and the font licence:"
!define MUI_LICENSEPAGE_TEXT_BOTTOM "Click Next to continue."
!define MUI_LICENSEPAGE_BUTTON "&Next >"
!insertmacro MUI_PAGE_LICENSE "README-WINDOWS.txt"
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!define MUI_FINISHPAGE_TITLE "${NAME} is ready"
!define MUI_FINISHPAGE_TEXT "To type in Rohingya, press the Windows key + Space and choose ${NAME}.$\r$\n$\r$\nIf a program was open during the installation, close it and open it again."
!define MUI_FINISHPAGE_RUN "$INSTDIR\${SETTINGS}"
!define MUI_FINISHPAGE_RUN_TEXT "Open ${NAME} Settings"
!define MUI_FINISHPAGE_RUN_NOTCHECKED
!define MUI_FINISHPAGE_SHOWREADME "$INSTDIR\README-WINDOWS.txt"
!define MUI_FINISHPAGE_SHOWREADME_TEXT "Show the guide"
!define MUI_FINISHPAGE_SHOWREADME_NOTCHECKED
!define MUI_FINISHPAGE_LINK "www.rohingyalanguageinstitute.org"
!define MUI_FINISHPAGE_LINK_LOCATION "${SITE}"
!insertmacro MUI_PAGE_FINISH

!insertmacro MUI_UNPAGE_WELCOME
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!insertmacro MUI_UNPAGE_FINISH
!insertmacro MUI_LANGUAGE "English"
BrandingText "${PUBLISHER}"

Function .onInit
  ${IfNot} ${RunningX64}
    MessageBox MB_OK|MB_ICONSTOP "${NAME} needs 64-bit Windows 10 or 11." /SD IDOK
    Abort
  ${EndIf}
  SetRegView 64
FunctionEnd

; ---- Everything is installed and switched on; no choices to make ----
Section "-Keyboard"
  SetRegView 64
  ${DisableX64FSRedirection}
  SetOutPath "$INSTDIR"
  File "out\RLIRohingyaPhonetic-x86_64.dll"
  File "out\RLIRohingyaPhonetic-i686.dll"
  File "out\${SETTINGS}"
  File "add-language.ps1"
  File "README-WINDOWS.txt"
  File "rli.ico"
  ; Word suggestions and line direction are on. A choice the person made earlier in Settings is kept on update.
  ClearErrors
  ReadRegDWORD $0 HKCU "${CFGKEY}" "Suggestions"
  ${If} ${Errors}
    WriteRegDWORD HKCU "${CFGKEY}" "Suggestions" 1
  ${EndIf}
  ClearErrors
  ReadRegDWORD $0 HKCU "${CFGKEY}" "AutoDirection"
  ${If} ${Errors}
    WriteRegDWORD HKCU "${CFGKEY}" "AutoDirection" 1
  ${EndIf}
  ; Adds the Rohingya language, registers both keyboard files, puts the keyboard on the language
  nsExec::ExecToLog 'powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$INSTDIR\add-language.ps1" -Dir "$INSTDIR"'
  Pop $0
  ${If} $0 != 0
    MessageBox MB_OK|MB_ICONEXCLAMATION "The keyboard was installed, but Windows did not finish adding the language Rohingya.$\r$\n$\r$\nOpen Settings > Time & language > Language & region to check, or run Setup again.$\r$\nDetails: %TEMP%\RLIRohingyaPhonetic-setup.log" /SD IDOK
  ${EndIf}
  WriteUninstaller "$INSTDIR\Uninstall.exe"
  ; Settings > Apps > Installed apps
  WriteRegStr HKLM "${UNKEY}" "DisplayName" "${NAME}"
  WriteRegStr HKLM "${UNKEY}" "DisplayVersion" "${VERSION}"
  WriteRegStr HKLM "${UNKEY}" "Publisher" "${PUBLISHER}"
  WriteRegStr HKLM "${UNKEY}" "DisplayIcon" "$INSTDIR\rli.ico"
  WriteRegStr HKLM "${UNKEY}" "InstallLocation" "$INSTDIR"
  WriteRegStr HKLM "${UNKEY}" "Comments" "Rohingya Keyboard by RLI"
  WriteRegStr HKLM "${UNKEY}" "URLInfoAbout" "${SITE}"
  WriteRegStr HKLM "${UNKEY}" "HelpLink" "${SITE}"
  WriteRegStr HKLM "${UNKEY}" "UninstallString" '"$INSTDIR\Uninstall.exe"'
  WriteRegStr HKLM "${UNKEY}" "QuietUninstallString" '"$INSTDIR\Uninstall.exe" /S'
  WriteRegDWORD HKLM "${UNKEY}" "VersionMajor" 2
  WriteRegDWORD HKLM "${UNKEY}" "VersionMinor" 0
  WriteRegDWORD HKLM "${UNKEY}" "NoModify" 1
  WriteRegDWORD HKLM "${UNKEY}" "NoRepair" 1
SectionEnd

!macro AddFont FILE REGNAME
  ; A copy the computer already had (from Google or another program) is left as it is, and kept on uninstall.
  ReadRegStr $1 HKLM "${FONTREG}" "${REGNAME}"
  ${If} $1 == ""
  ${OrIfNot} ${FileExists} "$FONTS\${FILE}"
    File "..\fonts\${FILE}"
    WriteRegStr HKLM "${FONTREG}" "${REGNAME}" "${FILE}"
    WriteRegDWORD HKLM "${CFGKEY}" "${FILE}" 1
    System::Call 'gdi32::AddFontResourceW(w "$FONTS\${FILE}") i.r0'
  ${EndIf}
!macroend
!macro RemoveFont FILE REGNAME
  System::Call 'gdi32::RemoveFontResourceW(w "$FONTS\${FILE}") i.r0'
  DeleteRegValue HKLM "${FONTREG}" "${REGNAME}"
  Delete /REBOOTOK "$FONTS\${FILE}"
!macroend

Section "-Font"
  SetOutPath "$FONTS"
  ; The font of version 2.0.0 test builds ("Rohingya Keyboard RLI") is replaced by Google's Noto.
  ReadRegStr $1 HKLM "${FONTREG}" "${OLDFONTNAME}"
  ${If} $1 == "${OLDFONT}"
    !insertmacro RemoveFont "${OLDFONT}" "${OLDFONTNAME}"
  ${EndIf}
  !insertmacro AddFont "${FONT1}" "${FONT1NAME}"
  !insertmacro AddFont "${FONT2}" "${FONT2NAME}"
  SendMessage ${HWND_BROADCAST} ${WM_FONTCHANGE} 0 0 /TIMEOUT=2000
SectionEnd

Section "-StartMenu"
  SetShellVarContext all
  CreateShortcut "$SMPROGRAMS\${NAME} Settings.lnk" "$INSTDIR\${SETTINGS}" "" "$INSTDIR\rli.ico" 0 SW_SHOWNORMAL "" "Rohingya Keyboard by RLI"
  SetShellVarContext current
SectionEnd

Section "-Size"
  ${GetSize} "$INSTDIR" "/S=0K" $0 $1 $2
  IntFmt $0 "0x%08X" $0
  WriteRegDWORD HKLM "${UNKEY}" "EstimatedSize" "$0"
SectionEnd


; ---- Uninstall: removes everything Setup added ----
Section "Uninstall"
  SetRegView 64
  ${DisableX64FSRedirection}
  nsExec::ExecToLog 'powershell.exe -NoProfile -ExecutionPolicy Bypass -File "$INSTDIR\add-language.ps1" -Dir "$INSTDIR" -Remove'
  Pop $0
  ; Only fonts this Setup added are removed (marked under the Institute's key).
  ReadRegDWORD $1 HKLM "${CFGKEY}" "${FONT1}"
  ${If} $1 == 1
    !insertmacro RemoveFont "${FONT1}" "${FONT1NAME}"
  ${EndIf}
  ReadRegDWORD $1 HKLM "${CFGKEY}" "${FONT2}"
  ${If} $1 == 1
    !insertmacro RemoveFont "${FONT2}" "${FONT2NAME}"
  ${EndIf}
  ReadRegStr $1 HKLM "${FONTREG}" "${OLDFONTNAME}"
  ${If} $1 == "${OLDFONT}"
    !insertmacro RemoveFont "${OLDFONT}" "${OLDFONTNAME}"
  ${EndIf}
  SendMessage ${HWND_BROADCAST} ${WM_FONTCHANGE} 0 0 /TIMEOUT=2000
  DeleteRegKey HKLM "${CFGKEY}"
  DeleteRegKey HKCU "${CFGKEY}"
  SetRegView 32
  DeleteRegKey HKLM "${CFGKEY}"
  SetRegView 64
  SetShellVarContext all
  Delete "$SMPROGRAMS\${NAME} Settings.lnk"
  SetShellVarContext current
  Delete /REBOOTOK "$INSTDIR\RLIRohingyaPhonetic-x86_64.dll"
  Delete /REBOOTOK "$INSTDIR\RLIRohingyaPhonetic-i686.dll"
  Delete /REBOOTOK "$INSTDIR\${SETTINGS}"
  Delete "$INSTDIR\add-language.ps1"
  Delete "$INSTDIR\README-WINDOWS.txt"
  Delete "$INSTDIR\rli.ico"
  Delete "$INSTDIR\Uninstall.exe"
  RMDir /REBOOTOK "$INSTDIR"
  RMDir "$PROGRAMFILES64\Rohingya Language Institute"
  DeleteRegKey HKLM "${UNKEY}"
SectionEnd
