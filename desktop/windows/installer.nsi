; Rohingya Phonetic Keyboard for Windows - installer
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
!define NAME "Rohingya Phonetic Keyboard"
!define OLDNAME "RLI Rohingya Phonetic"            ; the name up to 2.0.20: its Start menu entry is taken away
!define VERSION "2.0.21"
!define PUBLISHER "Shofi Alom"
!define UNKEY "Software\Microsoft\Windows\CurrentVersion\Uninstall\RLIRohingyaPhonetic"
!define CFGKEY "Software\Rohingya Language Institute\RLI Rohingya Phonetic"
; Font (SIL Open Font License, see ..\fonts\SOURCE.md): RLI Sans 1.002, Regular only. Applications make bold from it.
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
OutFile "out\Rohingya-Phonetic-Keyboard-${VERSION}-Windows-Setup.exe"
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
; The two-step build (build.sh programs, then build.sh installer): the uninstaller is written out as a file, signed
; outside, and put back in place of the one made here.
!ifdef UNINSTALLER_OUT
  !uninstfinalize 'cp -f "%1" "${UNINSTALLER_OUT}"' = 0
!endif
!ifdef UNINSTALLER_IN
  !uninstfinalize 'cp -f "${UNINSTALLER_IN}" "%1"' = 0
!endif
!ifdef SIGN
  !uninstfinalize '${SIGN} "%1"' = 0
  !finalize '${SIGN} "%1"' = 0
!endif

; ---- Wizard pages (Modern UI with the Rohingya Phonetic Keyboard logo) ----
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
!define MUI_WELCOMEPAGE_TEXT "Rohingya Phonetic Keyboard.$\r$\n$\r$\nSetup will install the standard keyboard layout published by Shofi Alom, Founder of the Rohingya Language Institute: a phonetic layout based on the US key positions, with Sakin added automatically at the end of a word.$\r$\n$\r$\nIt adds the keyboard to your Windows keyboard list as its own entry, after English. Nothing you type is stored or sent.$\r$\n$\r$\nDesigned, developed, and built by Shofi Alom.$\r$\n$\r$\nClick Next to continue."
!insertmacro MUI_PAGE_WELCOME
!define MUI_PAGE_HEADER_TEXT "Important information"
!define MUI_PAGE_HEADER_SUBTEXT "Please read the following before installing ${NAME}."
!define MUI_LICENSEPAGE_TEXT_TOP "About the keyboard, privacy and the font licence:"
!define MUI_LICENSEPAGE_TEXT_BOTTOM "Click Next to continue."
!define MUI_LICENSEPAGE_BUTTON "&Next >"
!insertmacro MUI_PAGE_LICENSE "README-WINDOWS.txt"
!define MUI_PAGE_CUSTOMFUNCTION_PRE SkipFolderPageOnUpdate
!insertmacro MUI_PAGE_DIRECTORY
!insertmacro MUI_PAGE_INSTFILES
!define MUI_FINISHPAGE_TITLE "${NAME} is ready"
!define MUI_FINISHPAGE_TEXT "${NAME} is now in your keyboard list.$\r$\n$\r$\nTo type in Rohingya, press the Windows key + Space and choose Rohingya. Press it again to go back to English.$\r$\n$\r$\nIf a program was open during the installation, close it and open it again."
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
  ; An update or repair always goes into the folder the keyboard is installed in: its files, and a font of the
  ; person's that was kept there at the first install, stay in one place. (The entry is in the 64-bit part of the
  ; registry, which the line "InstallDirRegKey" above does not read.) The folder page is shown only for a first
  ; install.
  Call InstalledFolder
  ${If} $0 != ""
    StrCpy $INSTDIR $0
  ${EndIf}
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
; $0 = the folder the keyboard is installed in, or the folder where an unfinished removal left a font of the
; person's to be put back; empty for a first install, and when that folder can no longer be reached (its drive is
; gone), so that Setup can still be run into another folder.
Function InstalledFolder
  ReadRegStr $0 HKLM "${UNKEY}" "InstallLocation"
  ${If} $0 == ""
    ReadRegStr $0 HKLM "${CFGKEY}" "FontFolder"
    ${IfNot} ${FileExists} "$0\fonts\kept-${FONT1}"
      StrCpy $0 ""
    ${EndIf}
  ${EndIf}
  ${If} $0 != ""
    ClearErrors
    CreateDirectory "$0"
    ${If} ${Errors}
      StrCpy $0 ""
    ${EndIf}
  ${EndIf}
FunctionEnd
Function SkipFolderPageOnUpdate
  Call InstalledFolder
  ${If} $0 != ""
    Abort
  ${EndIf}
FunctionEnd

; A file that is still in use is removed by Windows at the next restart, whenever the person restarts anyway.
; Setup never asks for a restart: NSIS's /REBOOTOK
; turned on a "Reboot now" choice on the last page, so it is not used; MoveFileEx is called directly instead.
!macro DeleteLater P
  Delete "${P}"
  ${If} ${FileExists} "${P}"
    System::Call 'kernel32::MoveFileExW(w "${P}", p 0, i 4) i.r0'   ; 4 = MOVEFILE_DELAY_UNTIL_REBOOT
  ${EndIf}
!macroend

; A keyboard file that Windows has loaded into open programs cannot be overwritten ("Error opening file for writing",
; found on the first update over 2.0.0). Windows does allow renaming it, so the old file is moved aside and
; removed by Windows at the next restart (no restart is asked for); programs that are already open keep the old copy until they close, new ones use the new.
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

; The same two steps for a file in another folder (Windows on Arm: System32, see the keyboard section).
!macro MoveAsideIn D F
  ${If} ${FileExists} "${D}\${F}"
    Delete "${D}\${F}"
    ${If} ${FileExists} "${D}\${F}"
      StrCpy $9 1
      ${Do}
        Delete "${D}\${F}.old$9"
        ClearErrors
        Rename "${D}\${F}" "${D}\${F}.old$9"
        ${IfNot} ${Errors}
          !insertmacro DeleteLater "${D}\${F}.old$9"
          ${Break}
        ${EndIf}
        IntOp $9 $9 + 1
      ${LoopUntil} $9 > 30
    ${EndIf}
  ${EndIf}
!macroend
!macro DeleteOldIn D F
  StrCpy $9 1
  ${Do}
    !insertmacro DeleteLater "${D}\${F}.old$9"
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
  ; Windows on Arm: x64 and ARM64 programs read one registration. It names the forwarder, and Windows leads each
  ; program from there to the keyboard file of its own kind. The two files go onto Arm computers only.
  !if /FileExists "out\RLIRohingyaPhonetic-aarch64.dll"
  ${If} ${IsNativeARM64}
    !insertmacro MoveAside "RLIRohingyaPhonetic-aarch64.dll"
    !insertmacro MoveAside "RLIRohingyaPhonetic-arm64x.dll"
    File "out\RLIRohingyaPhonetic-aarch64.dll"
    File "out\RLIRohingyaPhonetic-arm64x.dll"
    ; The forwarder names its two keyboard files by name only. A program that lets Windows look for files in System32
    ; alone (the Start menu's search and Settings do) finds neither beside the forwarder, and the keyboard cannot start
    ; there (measured 2 Jan 2027, Windows 11 on Arm: the forwarder loads, DllGetClassObject is not found, error 127).
    ; So the two keyboard files are also put in System32. x64 programs on Arm read the same System32.
    SetOutPath "$SYSDIR"
    !insertmacro MoveAsideIn "$SYSDIR" "RLIRohingyaPhonetic-aarch64.dll"
    !insertmacro MoveAsideIn "$SYSDIR" "RLIRohingyaPhonetic-x86_64.dll"
    File "out\RLIRohingyaPhonetic-aarch64.dll"
    File "out\RLIRohingyaPhonetic-x86_64.dll"
    SetOutPath "$INSTDIR"
  ${EndIf}
  !endif
  File "out\${SETTINGS}"
  File "out\RLIRohingyaPhoneticAddLanguage.exe"
  File "out\add-language.ps1"
  File "README-WINDOWS.txt"
  File "rli.ico"
  ; The keyboard keeps its own copy of the font: the helper checks Windows' copy against it at every sign-in and
  ; loads it for the session when Windows' copy is missing or different.
  ; An upgrade: the font an earlier version installed is marked as the keyboard's own while that version's own copy
  ; is still here to compare with (see claim_font in the helper).
  nsExec::ExecToLog '"$INSTDIR\RLIRohingyaPhoneticAddLanguage.exe" --claim-font'
  Pop $0
  ; From here on the copy of the font in the keyboard's folder is this version's, and no longer tells whose the
  ; font in Windows' Fonts folder is (noted whether or not the helper ran).
  WriteRegDWORD HKLM "${CFGKEY}" "FontRules" 1
  SetOutPath "$INSTDIR\fonts"
  File "..\fonts\${FONT1}"
  SetOutPath "$INSTDIR"
  ; An uninstall since the last restart may have marked these file names for removal at the next restart (their
  ; old copies were still open). The new files carry the same names, so those marks are taken off here.
  nsExec::ExecToLog '"$INSTDIR\RLIRohingyaPhoneticAddLanguage.exe" --keep-files "$INSTDIR"'
  Pop $0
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
  ; Registers both keyboard files (the keyboard's own entry is enabled by default) and takes it off English (United States)
  ; (the script waits for each step, tries up to 3 times, and writes %TEMP%\RLIRohingyaPhonetic-setup.log; no message box)
  nsExec::ExecToLog '"$SYSDIR\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -NonInteractive -ExecutionPolicy Bypass -File "$INSTDIR\add-language.ps1" -Dir "$INSTDIR"'
  Pop $0
  ; Then Windows' own function puts the keyboard in the list and the list is read back (its own entry;
  ; only if Windows refuses every language number, under English (United States)). This is the step that must never fail: without it Windows key + Space cannot work.
  ; Where a font of the person's may be kept from here on: should this run be cut short, the next one comes back
  ; to this folder (see InstalledFolder).
  WriteRegStr HKLM "${CFGKEY}" "FontFolder" "$INSTDIR"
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
  WriteRegStr HKLM "${UNKEY}" "Comments" "Designed, developed, and built by Shofi Alom"
  WriteRegStr HKLM "${UNKEY}" "URLInfoAbout" "${SITE}"
  WriteRegStr HKLM "${UNKEY}" "HelpLink" "${SITE}"
  WriteRegStr HKLM "${UNKEY}" "UninstallString" '"$INSTDIR\Uninstall.exe"'
  WriteRegStr HKLM "${UNKEY}" "QuietUninstallString" '"$INSTDIR\Uninstall.exe" /S'
  WriteRegDWORD HKLM "${UNKEY}" "VersionMajor" 2
  WriteRegDWORD HKLM "${UNKEY}" "VersionMinor" 0
  WriteRegDWORD HKLM "${UNKEY}" "NoModify" 1
  WriteRegDWORD HKLM "${UNKEY}" "NoRepair" 1
SectionEnd

; A file that may be open in a program (an installed font is): deleted, or when Windows holds it, renamed aside
; (allowed for a file in use) with only the renamed copy marked for removal at the next restart. The name itself is
; never marked, so a file installed again under that name before the restart is not removed by it.
!macro RemoveHeldFile P
  Delete "${P}"
  ${If} ${FileExists} "${P}"
    StrCpy $9 1
    ${Do}
      Delete "${P}.old$9"
      ClearErrors
      Rename "${P}" "${P}.old$9"
      ${IfNot} ${Errors}
        !insertmacro DeleteLater "${P}.old$9"
        ${Break}
      ${EndIf}
      IntOp $9 $9 + 1
    ${LoopUntil} $9 > 30
  ${EndIf}
!macroend
; The font in Windows' Fonts folder is the helper's work (RLIRohingyaPhoneticAddLanguage.exe --setup, run before this
; section): it writes down whose copy is there, keeps a different copy from elsewhere and puts the keyboard's own
; version in place. Only if no font is there after that does Setup add it itself. It never replaces a file, and a
; name in Windows' list of fonts that points to another file is left as it is.
!macro AddFont FILE REGNAME
  ${IfNot} ${FileExists} "$FONTS\${FILE}"
    DeleteRegValue HKLM "${CFGKEY}" "FontHash"                   ; the helper's note of an earlier file no longer holds
    DeleteRegValue HKLM "${CFGKEY}" "FontHashNext"
    SetOverwrite try
    File "..\fonts\${FILE}"
    SetOverwrite on
    ${If} ${FileExists} "$FONTS\${FILE}"
      WriteRegDWORD HKLM "${CFGKEY}" "FontBySetup" 1             ; the file is this run's folder copy (see claim_font)
      ReadRegStr $1 HKLM "${FONTREG}" "${REGNAME}"
      ${If} $1 == ""
        WriteRegStr HKLM "${FONTREG}" "${REGNAME}" "${FILE}"
      ${EndIf}
      ${IfNot} ${FileExists} "$INSTDIR\fonts\kept-${FILE}"
        WriteRegDWORD HKLM "${CFGKEY}" "${FILE}" 1
        WriteRegDWORD HKLM "${CFGKEY}" "FontOwner" 1
      ${EndIf}
      System::Call 'gdi32::AddFontResourceW(w "$FONTS\${FILE}") i.r0'
    ${EndIf}
  ${EndIf}
!macroend
!macro RemoveFont FILE REGNAME
  System::Call 'gdi32::RemoveFontResourceW(w "$FONTS\${FILE}") i.r0'
  DeleteRegValue HKLM "${FONTREG}" "${REGNAME}"
  !insertmacro RemoveHeldFile "$FONTS\${FILE}"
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
  Delete "$SMPROGRAMS\${OLDNAME} Settings.lnk"
  CreateShortcut "$SMPROGRAMS\${NAME} Settings.lnk" "$INSTDIR\${SETTINGS}" "" "$INSTDIR\rli.ico" 0 SW_SHOWNORMAL "" "Designed, developed, and built by Shofi Alom"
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
  ; Windows writes a note for this person when the keyboard is unregistered (switched off). It names this keyboard
  ; only, and goes with it. The notes of other keyboards are not touched.
  DeleteRegKey HKCU "Software\Microsoft\CTF\TIP\{B9D4760F-4C07-44E5-86C5-54B783A942D2}"
  ; The font in Windows' Fonts folder: the helper takes out only a file that still is the one Setup put there, and
  ; puts back a copy of the person's font that was kept at install (see remove_font in the helper). A font the
  ; person had, or has installed since, stays.
  nsExec::ExecToLog '"$INSTDIR\RLIRohingyaPhoneticAddLanguage.exe" --remove-font'
  Pop $8                                                         ; 0: nothing of the font's is left to do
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
  ; If the font could not be finished now (a program holds it, or a font of the person's is still kept in the
  ; keyboard's folder), what is written down about it stays, so a later Setup or removal knows whose each file is.
  ; The notes go only after the keyboard's folder copy of the font is gone: a removal cut short in between must
  ; not leave that copy without the note that says it proves nothing about the font in Windows' Fonts folder.
  !insertmacro RemoveHeldFile "$INSTDIR\fonts\${FONT1}"
  ${If} $8 == 0
  ${AndIfNot} ${FileExists} "$INSTDIR\fonts\${FONT1}"
    DeleteRegKey HKLM "${CFGKEY}"
  ${Else}
    DeleteRegValue HKLM "${CFGKEY}" "${NOTOREGULAR}"
    DeleteRegValue HKLM "${CFGKEY}" "${NOTOBOLD}"
    WriteRegStr HKLM "${CFGKEY}" "FontFolder" "$INSTDIR"
  ${EndIf}
  DeleteRegKey HKCU "${CFGKEY}"
  SetRegView 32
  DeleteRegKey HKLM "${CFGKEY}"
  SetRegView 64
  SetShellVarContext all
  Delete "$SMPROGRAMS\${NAME} Settings.lnk"
  Delete "$SMPROGRAMS\${OLDNAME} Settings.lnk"
  SetShellVarContext current
  ; A file still open is moved aside first, so only the moved copy waits for the restart and a new install under the
  ; same name is never removed by it.
  !insertmacro MoveAside "RLIRohingyaPhonetic-x86_64.dll"
  !insertmacro MoveAside "RLIRohingyaPhonetic-i686.dll"
  !insertmacro MoveAside "${SETTINGS}"
  !insertmacro DeleteOld "RLIRohingyaPhonetic-x86_64.dll"
  !insertmacro DeleteOld "RLIRohingyaPhonetic-i686.dll"
  !insertmacro MoveAside "RLIRohingyaPhonetic-aarch64.dll"
  !insertmacro MoveAside "RLIRohingyaPhonetic-arm64x.dll"
  !insertmacro DeleteOld "RLIRohingyaPhonetic-aarch64.dll"
  !insertmacro DeleteOld "RLIRohingyaPhonetic-arm64x.dll"
  ; The copies in System32 (Windows on Arm only; elsewhere there is nothing to find).
  !insertmacro MoveAsideIn "$SYSDIR" "RLIRohingyaPhonetic-aarch64.dll"
  !insertmacro MoveAsideIn "$SYSDIR" "RLIRohingyaPhonetic-x86_64.dll"
  !insertmacro DeleteOldIn "$SYSDIR" "RLIRohingyaPhonetic-aarch64.dll"
  !insertmacro DeleteOldIn "$SYSDIR" "RLIRohingyaPhonetic-x86_64.dll"
  !insertmacro DeleteOld "${SETTINGS}"
  !insertmacro MoveAside "RLIRohingyaPhoneticAddLanguage.exe"
  !insertmacro DeleteOld "RLIRohingyaPhoneticAddLanguage.exe"
  Delete "$INSTDIR\fonts\kept-${FONT1}.part"
  RMDir "$INSTDIR\fonts"
  ; A copy of the person's font that could not be put back stays where it is, and so does its folder.
  ${If} ${FileExists} "$INSTDIR\fonts\*.*"
  ${AndIfNot} ${FileExists} "$INSTDIR\fonts\kept-${FONT1}"
    System::Call 'kernel32::MoveFileExW(w "$INSTDIR\fonts", p 0, i 4) i.r0'   ; after the renamed copy, at the next restart
  ${EndIf}
  Delete "$INSTDIR\add-language.ps1"
  Delete "$INSTDIR\README-WINDOWS.txt"
  Delete "$INSTDIR\rli.ico"
  Delete "$INSTDIR\Uninstall.exe"
  RMDir "$INSTDIR"
  ${If} ${FileExists} "$INSTDIR\*.*"
  ${AndIfNot} ${FileExists} "$INSTDIR\fonts\kept-${FONT1}"
    System::Call 'kernel32::MoveFileExW(w "$INSTDIR", p 0, i 4) i.r0'   ; empty folder removed at the next restart
  ${EndIf}
  RMDir "$PROGRAMFILES64\Rohingya Language Institute"
  DeleteRegKey HKLM "${UNKEY}"
SectionEnd
