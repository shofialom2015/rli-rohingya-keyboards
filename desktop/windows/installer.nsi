; RLI Rohingya Phonetic for Windows - installer
; Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute.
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
!define VERSION "2.0.9"
!define PUBLISHER "Shofi Alom"
!define UNKEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\RLIRohingyaPhonetic"
!define CFGKEY "Software\Rohingya Language Institute\RLI Rohingya Phonetic"
; Font (SIL Open Font License, see ..\fonts\SOURCE.md): RLI Sans, Regular only. Applications make bold from it.
!define FONTREG "Software\Microsoft\Windows NT\CurrentVersion\Fonts"
!define FONT1 "RLISans-Regular.ttf"
!define FONT1NAME "RLI Sans (TrueType)"
; Fonts of earlier versions, removed when this Setup or its uninstaller runs (only copies this keyboard installed).
!define OLDFONT "RohingyaKeyboardRLI-Regular.ttf"
!define OLDFONTNAME "Rohingya Keyboard RLI (TrueType)"
!define NOTOREGULAR "NotoSansHanifiRohingya-Regular.ttf"
!define NOTOREGULARNAME "Noto Sans Hanifi Rohingya (TrueType)"
!define NOTOBOLD "NotoSansHanifiRohingya-Bold.ttf"
!define NOTOBOLDNAME "Noto Sans Hanifi Rohingya Bold (TrueType)"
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
VIAddVersionKey "LegalCopyright" "© 2026 Shofi Alom, Founder of the Rohingya Language Institute"
VIAddVersionKey "FileDescription" "${NAME} Setup"
VIAddVersionKey "FileVersion" "${VERSION}"
VIAddVersionKey "ProductVersion" "${VERSION}"
!ifdef SIGN
  !uninstfinalize '${SIGN} "%1"' = 0
  !finalize '${SIGN} "%1"' = 0
!endif
; Signing service that signs files outside this build (build.sh programs / build.sh installer): the first run
; saves a copy of the uninstaller, the second run puts the signed copy in its place.
!ifdef UNINSTALLER_OUT
  !uninstfinalize 'cp -f "%1" "${UNINSTALLER_OUT}"' = 0
!endif
!ifdef UNINSTALLER_IN
  !uninstfinalize 'cp -f "${UNINSTALLER_IN}" "%1"' = 0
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
!define MUI_WELCOMEPAGE_TEXT "Rohingya Keyboard by RLI.$\r$\n$\r$\nSetup will install the standard keyboard layout published by Shofi Alom, Founder of the Rohingya Language Institute: a phonetic layout based on the US key positions, with Sakin added automatically at the end of a word.$\r$\n$\r$\nIt adds the keyboard to your Windows keyboard list, under English (United States). Nothing you type is stored or sent.$\r$\n$\r$\nDesigned, developed, and built by Shofi Alom.$\r$\n$\r$\nClick Next to continue."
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
!define MUI_FINISHPAGE_TEXT "${NAME} is now in your keyboard list.$\r$\n$\r$\nTo type in Rohingya, press the Windows key + Space and choose ${NAME}. Press it again to go back to English.$\r$\n$\r$\nIf a program was open during the installation, close it and open it again."
!define MUI_FINISHPAGE_LINK "www.rohingyalanguageinstitute.org"
!define MUI_FINISHPAGE_LINK_LOCATION "${SITE}"
!define MUI_FINISHPAGE_NOREBOOTSUPPORT
!insertmacro MUI_PAGE_FINISH

!insertmacro MUI_UNPAGE_WELCOME
!insertmacro MUI_UNPAGE_CONFIRM
!insertmacro MUI_UNPAGE_INSTFILES
!define MUI_UNFINISHPAGE_NOREBOOTSUPPORT
!insertmacro MUI_UNPAGE_FINISH
!insertmacro MUI_LANGUAGE "English"
BrandingText "Published by ${PUBLISHER}"

Function .onInit
  ${IfNot} ${RunningX64}
    MessageBox MB_OK|MB_ICONSTOP "${NAME} needs 64-bit Windows 10 or 11." /SD IDOK
    Abort
  ${EndIf}
  SetRegView 64
  ; An earlier installation is found: say so in plain words and ask before replacing it.
  ; Silent installs (/S, Microsoft Store, winget) replace it without asking.
  ReadRegStr $0 HKLM "${UNKEY}" "DisplayVersion"
  ${If} $0 != ""
    ${If} $0 == "${VERSION}"
      MessageBox MB_YESNO|MB_ICONQUESTION "${NAME} ${VERSION} is already installed on this computer.$\r$\n$\r$\nDo you want to install it again? This repairs the installation.$\r$\n$\r$\nYour keyboard stays in your keyboard list and your settings are kept." /SD IDYES IDYES +2
      Quit
    ${Else}
      MessageBox MB_YESNO|MB_ICONQUESTION "${NAME} $0 is already installed on this computer.$\r$\n$\r$\nDo you want to replace it with version ${VERSION}?$\r$\n$\r$\nYour keyboard stays in your keyboard list and your settings are kept. Programs that are open now use the new version after you close them and open them again." /SD IDYES IDYES +2
      Quit
    ${EndIf}
  ${EndIf}
FunctionEnd

; A file that is still in use is removed by Windows at the next restart, whenever the person restarts anyway.
; Setup never asks for a restart: NSIS's /REBOOTOK turns on a "Reboot now" choice on the last page, so it is not
; used; MoveFileEx is called directly instead.
!macro DeleteLater P
  Delete "${P}"
  ${If} ${FileExists} "${P}"
    System::Call 'kernel32::MoveFileExW(w "${P}", p 0, i 4) i.r0'   ; 4 = MOVEFILE_DELAY_UNTIL_REBOOT
  ${EndIf}
!macroend

; A keyboard file that Windows has loaded into open programs cannot be overwritten ("Error opening file for writing",
; found on the first update over 2.0.0). Windows does allow renaming it, so the old file is moved aside and
; removed by Windows at the next restart (no restart is asked for). Programs that are already open keep the old copy
; until they close; new ones use the new file.
!macro MoveAside F
  ${If} ${FileExists} "$INSTDIR\${F}"
    Delete "$INSTDIR\${F}"
    ${If} ${FileExists} "$INSTDIR\${F}"
      StrCpy $9 1
      ${Do}
        Delete "$INSTDIR\${F}.old$9"
        ClearErrors
        Rename "$INSTDIR\${F}" "$INSTDIR\${F}.old$9"
        ${IfNot} ${Errors}
          !insertmacro DeleteLater "$INSTDIR\${F}.old$9"
          ${Break}
        ${EndIf}
        IntOp $9 $9 + 1
      ${LoopUntil} $9 > 30
    ${EndIf}
  ${EndIf}
!macroend
!macro DeleteOld F
  StrCpy $9 1
  ${Do}
    !insertmacro DeleteLater "$INSTDIR\${F}.old$9"
    IntOp $9 $9 + 1
  ${LoopUntil} $9 > 30
!macroend

; ---- Everything is installed and switched on; no choices to make ----
Section "-Keyboard"
  SetRegView 64
  ${DisableX64FSRedirection}
  SetOutPath "$INSTDIR"
  !insertmacro MoveAside "RLIRohingyaPhonetic-x86_64.dll"
  !insertmacro MoveAside "RLIRohingyaPhonetic-i686.dll"
  !insertmacro MoveAside "${SETTINGS}"
  !insertmacro MoveAside "RLIRohingyaPhoneticAddLanguage.exe"
  File "out\RLIRohingyaPhonetic-x86_64.dll"
  File "out\RLIRohingyaPhonetic-i686.dll"
  File "out\${SETTINGS}"
  File "out\RLIRohingyaPhoneticAddLanguage.exe"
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
  ; Registers both keyboard files and puts the keyboard under English (United States), checked by reading the list back
  ; (the script waits for each step, tries up to 3 times, and writes %TEMP%\RLIRohingyaPhonetic-setup.log; no message box)
  nsExec::ExecToLog '"$SYSDIR\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "$INSTDIR\add-language.ps1" -Dir "$INSTDIR"'
  Pop $0
  ; Then Windows' own function puts the keyboard in the list and the list is read back (under English (United States);
  ; only if Windows refuses that, under the keyboard's own language). This is the step that must never fail: without it Windows key + Space cannot work.
  nsExec::ExecToLog '"$INSTDIR\RLIRohingyaPhoneticAddLanguage.exe" --setup'
  Pop $0
  ; Every user of this PC gets the keyboard at sign-in, once, with no window and no question
  ; (also the person who is signed in, if Setup ran under another administrator account or could not finish now).
  WriteRegStr HKLM "Software\Microsoft\Windows\CurrentVersion\Run" "RLI Rohingya Phonetic" '"$INSTDIR\RLIRohingyaPhoneticAddLanguage.exe"'
  ; And right now for the person signed in to this desktop, with their own rights (Explorer starts it as that person),
  ; in case Setup ran under another administrator account. It does nothing if this person is already set up.
  Exec '"$WINDIR\explorer.exe" "$INSTDIR\RLIRohingyaPhoneticAddLanguage.exe"'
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
  ; The font is always replaced with the copy in this Setup, also when it is
  ; already there and in use. Windows keeps an installed font open, so writing over it failed with "Error opening
  ; file for writing" on a real PC). Now: Windows is told to let go of it, and if the file is still held
  ; it is renamed aside (allowed for a file in use) and removed at the next restart. Never a message box.
  StrCpy $8 0
  ${If} ${FileExists} "$FONTS\${FILE}"
    StrCpy $8 1
    ReadRegDWORD $1 HKLM "${CFGKEY}" "${FILE}"
    ${If} $1 == 1
      StrCpy $8 0          ; it is the copy this keyboard installed before: still ours
    ${EndIf}
    System::Call 'gdi32::RemoveFontResourceW(w "$FONTS\${FILE}") i.r0'
    Delete "$FONTS\${FILE}"
    ${If} ${FileExists} "$FONTS\${FILE}"
      StrCpy $9 1
      ${Do}
        Delete "$FONTS\${FILE}.old$9"
        ClearErrors
        Rename "$FONTS\${FILE}" "$FONTS\${FILE}.old$9"
        ${IfNot} ${Errors}
          !insertmacro DeleteLater "$FONTS\${FILE}.old$9"
          ${Break}
        ${EndIf}
        IntOp $9 $9 + 1
      ${LoopUntil} $9 > 30
    ${EndIf}
  ${EndIf}
  SetOverwrite try          ; if it still cannot be written, the copy that is there stays and Setup goes on
  File "..\fonts\${FILE}"
  SetOverwrite on
  ${If} ${FileExists} "$FONTS\${FILE}"
    WriteRegStr HKLM "${FONTREG}" "${REGNAME}" "${FILE}"
    ${If} $8 == 0
      WriteRegDWORD HKLM "${CFGKEY}" "${FILE}" 1   ; removed again on uninstall (a copy from elsewhere is kept)
    ${EndIf}
    System::Call 'gdi32::AddFontResourceW(w "$FONTS\${FILE}") i.r0'
  ${EndIf}
!macroend
!macro RemoveFont FILE REGNAME
  System::Call 'gdi32::RemoveFontResourceW(w "$FONTS\${FILE}") i.r0'
  DeleteRegValue HKLM "${FONTREG}" "${REGNAME}"
  !insertmacro DeleteLater "$FONTS\${FILE}"
!macroend

Section "-Font"
  SetOutPath "$FONTS"
  ; Earlier fonts are replaced: "Rohingya Keyboard RLI" (2.0.0 test builds) and the Noto Sans Hanifi Rohingya
  ; Regular and Bold that versions 2.0.0 to 2.0.8 installed (RLI Sans replaces them). A copy installed by anything
  ; else is kept.
  ReadRegStr $1 HKLM "${FONTREG}" "${OLDFONTNAME}"
  ${If} $1 == "${OLDFONT}"
    !insertmacro RemoveFont "${OLDFONT}" "${OLDFONTNAME}"
  ${EndIf}
  ReadRegDWORD $1 HKLM "${CFGKEY}" "${NOTOREGULAR}"
  ${If} $1 == 1
    !insertmacro RemoveFont "${NOTOREGULAR}" "${NOTOREGULARNAME}"
    DeleteRegValue HKLM "${CFGKEY}" "${NOTOREGULAR}"
  ${EndIf}
  ReadRegDWORD $1 HKLM "${CFGKEY}" "${NOTOBOLD}"
  ${If} $1 == 1
    !insertmacro RemoveFont "${NOTOBOLD}" "${NOTOBOLDNAME}"
    DeleteRegValue HKLM "${CFGKEY}" "${NOTOBOLD}"
  ${EndIf}
  !insertmacro AddFont "${FONT1}" "${FONT1NAME}"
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
  DeleteRegValue HKLM "Software\Microsoft\Windows\CurrentVersion\Run" "RLI Rohingya Phonetic"
  nsExec::ExecToLog '"$INSTDIR\RLIRohingyaPhoneticAddLanguage.exe" --remove'
  Pop $0
  nsExec::ExecToLog '"$SYSDIR\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "$INSTDIR\add-language.ps1" -Dir "$INSTDIR" -Remove'
  Pop $0
  ; Only fonts this Setup added are removed (marked under the Institute's key).
  ReadRegDWORD $1 HKLM "${CFGKEY}" "${FONT1}"
  ${If} $1 == 1
    !insertmacro RemoveFont "${FONT1}" "${FONT1NAME}"
  ${EndIf}
  ReadRegStr $1 HKLM "${FONTREG}" "${OLDFONTNAME}"
  ${If} $1 == "${OLDFONT}"
    !insertmacro RemoveFont "${OLDFONT}" "${OLDFONTNAME}"
  ${EndIf}
  ReadRegDWORD $1 HKLM "${CFGKEY}" "${NOTOREGULAR}"
  ${If} $1 == 1
    !insertmacro RemoveFont "${NOTOREGULAR}" "${NOTOREGULARNAME}"
  ${EndIf}
  ReadRegDWORD $1 HKLM "${CFGKEY}" "${NOTOBOLD}"
  ${If} $1 == 1
    !insertmacro RemoveFont "${NOTOBOLD}" "${NOTOBOLDNAME}"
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
  !insertmacro DeleteLater "$INSTDIR\RLIRohingyaPhonetic-x86_64.dll"
  !insertmacro DeleteLater "$INSTDIR\RLIRohingyaPhonetic-i686.dll"
  !insertmacro DeleteLater "$INSTDIR\${SETTINGS}"
  !insertmacro DeleteOld "RLIRohingyaPhonetic-x86_64.dll"
  !insertmacro DeleteOld "RLIRohingyaPhonetic-i686.dll"
  !insertmacro DeleteOld "${SETTINGS}"
  !insertmacro DeleteLater "$INSTDIR\RLIRohingyaPhoneticAddLanguage.exe"
  !insertmacro DeleteOld "RLIRohingyaPhoneticAddLanguage.exe"
  Delete "$INSTDIR\add-language.ps1"
  Delete "$INSTDIR\README-WINDOWS.txt"
  Delete "$INSTDIR\rli.ico"
  Delete "$INSTDIR\Uninstall.exe"
  RMDir "$INSTDIR"
  ${If} ${FileExists} "$INSTDIR\*.*"
    System::Call 'kernel32::MoveFileExW(w "$INSTDIR", p 0, i 4) i.r0'   ; empty folder removed at the next restart
  ${EndIf}
  RMDir "$PROGRAMFILES64\Rohingya Language Institute"
  DeleteRegKey HKLM "${UNKEY}"
SectionEnd
