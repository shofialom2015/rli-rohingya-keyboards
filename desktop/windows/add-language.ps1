# Registers Rohingya Phonetic Keyboard for Windows and tidies the person's keyboard list. The keyboard stands under
# the Rohingya language, which the language helper adds to the list (see addlang.cpp). English stays first and stays
# the default keyboard.
# Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute. No network; nothing typed is read here.
# Logs: %TEMP%\RLIRohingyaPhonetic-setup.log and %ProgramData%\RLI Rohingya Phonetic\setup.log.
#
#   -Dir <folder>          run by Setup (administrator): registers the keyboard files under every language number
#                          Windows may lend Rohingya, and takes the keyboard off English (United States)
#   -Dir <folder> -User    kept for earlier sign-in entries; the language helper does this work now
#   -Dir <folder> -Remove  run by the uninstaller
#   -Name <tag>            run by the language helper during Setup (administrator): names the tag Windows kept
#                          for the language "Rohingya", right to left
#   -Unname                takes that name out again (before the language is added anew, and on removal)
# After this script, Setup runs RLIRohingyaPhoneticAddLanguage.exe, which adds the Rohingya language, reads back the
# number Windows lent it, adds the keyboard under that number with Windows' own functions and checks the list again.
param([string]$Dir, [switch]$Remove, [switch]$User, [string]$Name, [switch]$Unname)
$ErrorActionPreference = 'Stop'
$tag   = 'rhg-Rohg'
$clsid = '{B9D4760F-4C07-44E5-86C5-54B783A942D2}'
$prof  = '{0BF6E755-2B23-405A-9AD0-885B6636A4AB}'
$keys  = @('HKLM:\Software\Rohingya Language Institute\RLI Rohingya Phonetic',
           'HKLM:\Software\WOW6432Node\Rohingya Language Institute\RLI Rohingya Phonetic')
$ukey  = 'HKCU:\Software\Rohingya Language Institute\RLI Rohingya Phonetic'
$dll64 = Join-Path $Dir 'RLIRohingyaPhonetic-x86_64.dll'
$dll32 = Join-Path $Dir 'RLIRohingyaPhonetic-i686.dll'
$dllArm = Join-Path $Dir 'RLIRohingyaPhonetic-aarch64.dll'   # on Windows on Arm only
$reg64 = Join-Path $env:SystemRoot 'System32\regsvr32.exe'
$reg32 = Join-Path $env:SystemRoot 'SysWOW64\regsvr32.exe'
$uprof = 'HKCU:\Control Panel\International\User Profile'
$log   = Join-Path $env:TEMP 'RLIRohingyaPhonetic-setup.log'
$pdata = $(if ($env:ProgramData) { $env:ProgramData } elseif ($env:TEMP) { $env:TEMP } else { '.' })
$log2  = Join-Path $pdata 'RLI Rohingya Phonetic\setup.log'   # second copy, easy to find for every user
function Log($m) {
  $line = "{0}  {1}" -f (Get-Date -Format s), $m
  try { Add-Content -Path $log -Value $line } catch {}
  try { New-Item -ItemType Directory -Force -Path (Split-Path $log2) | Out-Null; Add-Content -Path $log2 -Value $line } catch {}
}
function State($when) {
  try {
    foreach ($l in (Get-WinUserLanguageList)) { Log ("{0}: {1} tips={2}" -f $when, $l.LanguageTag, ($l.InputMethodTips -join ',')) }
    if (Test-Path $uprof) {
      foreach ($k in Get-ChildItem $uprof) {
        $t = (Get-ItemProperty $k.PSPath -ErrorAction SilentlyContinue).TransientLangId
        if ($t) { Log ("{0}: profile {1} TransientLangId=0x{2:X4}" -f $when, $k.PSChildName, $t) }
      }
    }
  } catch { Log ("state: " + $_) }
}
# regsvr32 is a windowed program: PowerShell does not wait for it unless told to. Version 2.0.0 did not wait,
# so the "remove old registration" and "register" runs could finish in the wrong order and leave no keyboard.
function RegSvr($exe, $dll, [switch]$Unregister) {
  if (-not (Test-Path $exe) -or -not (Test-Path $dll)) { return 0 }
  $a = @('/s'); if ($Unregister) { $a += '/u' }; $a += ('"{0}"' -f $dll)
  $p = Start-Process -FilePath $exe -ArgumentList $a -Wait -PassThru -WindowStyle Hidden
  Log ("regsvr32 {0} {1}: exit {2}" -f ($(if ($Unregister) {'/u'} else {''})), (Split-Path $dll -Leaf), $p.ExitCode)
  return $p.ExitCode
}
function Register-Dlls {
  $e = RegSvr $reg64 $dll64
  if ($e -ne 0) { throw "registering the 64-bit keyboard file failed (regsvr32 exit $e)" }
  [void](RegSvr $reg32 $dll32)
  # Windows on Arm: the ARM64 file registers last. x64 and ARM64 programs read the same entry, and this file writes
  # the forwarder's path into it, from where Windows leads each program to the keyboard file of its own kind.
  if (Test-Path $dllArm) {
    $e = RegSvr $reg64 $dllArm
    if ($e -ne 0) { throw "registering the ARM64 keyboard file failed (regsvr32 exit $e)" }
  }
}
function Unregister-Dlls {
  foreach ($one in @(@($reg64, $dllArm), @($reg64, $dll64), @($reg32, $dll32))) {
    try { [void](RegSvr $one[0] $one[1] -Unregister) } catch { Log ("unregistering {0}: {1}" -f (Split-Path $one[1] -Leaf), $_) }
  }
}
function Tip([int]$id) { '{0:X4}:{1}{2}' -f $id, $clsid, $prof }   # [int]: a bare 0x0409 argument arrives as text
function Rohingya($list) { $list | Where-Object { $_.LanguageTag -eq $tag -or $_.LanguageTag -like 'rhg*' } | Select-Object -First 1 }
# Our keyboard on any language other than Rohingya (for example "Private use (qaa-Latn)" left by version 2.0.0)
# is removed, and so is that language when it holds nothing else.
function Remove-Strays($list) {
  $changed = $false
  foreach ($l in @($list)) {
    if ($l.LanguageTag -like 'rhg*') { continue }
    $mine = @($l.InputMethodTips | Where-Object { $_ -like "*$clsid*" })
    if ($mine.Count -eq 0) { continue }
    foreach ($t in $mine) { [void]$l.InputMethodTips.Remove($t) }
    if ($l.InputMethodTips.Count -eq 0) { [void]$list.Remove($l) }
    $changed = $true
    Log ("removed our keyboard from {0}" -f $l.LanguageTag)
  }
  return $changed
}
function Ensure-Key($k) { if (-not (Test-Path $k)) { New-Item -Path $k -Force | Out-Null } }   # -Force on a key that is there would empty it
function Set-LangId($id) { foreach ($k in $keys) { Ensure-Key $k; New-ItemProperty -Path $k -Name 'LangId' -PropertyType DWord -Value $id -Force | Out-Null } }
# Versions 2.0.4 to 2.0.13 put the keyboard under English (United States). It is taken off English here; English
# itself and its own keyboards stay as they are.
function Remove-FromEnglish {
  $list = Get-WinUserLanguageList
  $en = $list | Where-Object { $_.LanguageTag -eq 'en-US' } | Select-Object -First 1
  if (-not $en) { return }
  $mine = @($en.InputMethodTips | Where-Object { $_ -like "*$clsid*" })
  if ($mine.Count -eq 0) { return }
  foreach ($t in $mine) { [void]$en.InputMethodTips.Remove($t) }
  Set-WinUserLanguageList $list -Force
  Log 'taken off English (United States)'
}
# English stays first and the person's own default keyboard is kept (Shofi 20 Dec 18:00Z). Version 2.0.3 made
# Rohingya Phonetic Keyboard the default keyboard; that setting is taken away again, so Windows uses its own default.
function Clear-OurOverride {
  try {
    $o = Get-WinDefaultInputMethodOverride
    if ($o -and ("$($o.InputMethodTip)" -like "*$clsid*")) { Remove-ItemProperty -Path $uprof -Name 'InputMethodOverride' -ErrorAction SilentlyContinue; Log 'default keyboard override of 2.0.3 removed' }
  } catch { Log ("override: " + $_) }
}
function Mark-Ready { Ensure-Key $ukey; New-ItemProperty -Path $ukey -Name 'LanguageReady' -PropertyType DWord -Value 2 -Force | Out-Null }

# The name of the language. Windows keeps the Rohingya language under a tag it has no name for, and shows the tag.
# The tag gets a definition of our own in Windows' store of such definitions: the same tag, named Rohingya, right
# to left, everything else as Windows has it. Windows' own builder writes it; it is taken out again on removal.
function Named-Tag { (Get-ItemProperty $keys[0] -ErrorAction SilentlyContinue).NamedLanguage }
function Note-Named([string]$t) { Ensure-Key $keys[0]; New-ItemProperty -Path $keys[0] -Name 'NamedLanguage' -PropertyType String -Value $t -Force | Out-Null }
function Is-Administrator {
  $me = New-Object Security.Principal.WindowsPrincipal ([Security.Principal.WindowsIdentity]::GetCurrent())
  $me.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}
function Name-Language([string]$t) {
  if ($t -notmatch '^rhg-[A-Za-z]{4}$') { Log "language name: [$t] is not a tag of the Rohingya language"; return $false }
  if (-not (Is-Administrator)) { Log 'language name: not run as administrator, left as it is'; return $true }
  $file = Join-Path $env:TEMP ("rohingya-{0}.ldml" -f [Guid]::NewGuid().ToString('N'))
  try {
    Add-Type -AssemblyName sysglobl
    $now = New-Object Globalization.CultureInfo $t
    if ($now.EnglishName -eq 'Rohingya') { Note-Named $t; Log "language name: [$t] is named Rohingya already"; return $true }
    Note-Named $t                                   # noted first: a definition must never stay behind unknown
    $b = New-Object Globalization.CultureAndRegionInfoBuilder $t, ([Globalization.CultureAndRegionModifiers]'Neutral, Replacement')
    $b.LoadDataFromCultureInfo($now)
    $b.CultureEnglishName = 'Rohingya'; $b.CultureNativeName = 'Rohingya'
    $b.IsRightToLeft = $true
    $b.Save($file)
    $text = [IO.File]::ReadAllText($file)
    $text = [regex]::Replace($text, '(<msLocale:(?:englishLanguage|nativeLanguage) type=")[^"]*(")', '${1}Rohingya${2}')
    [IO.File]::WriteAllText($file, $text)
    [Globalization.CultureAndRegionInfoBuilder]::CreateFromLdml($file).Register()
    Log "language name: [$t] is named Rohingya"
    return $true
  } catch { Log ("language name: [$t] not named: " + $_.Exception.Message); return $false }
  finally { Remove-Item $file -ErrorAction SilentlyContinue }
}
# Takes the definition out. The note of it goes only when the definition is gone (or was never there).
# Windows refuses while the language still holds its lent number (it then counts a region form of the tag as a child
# of the definition), and a running PowerShell keeps the list of definitions it read first. So each try is a
# PowerShell of its own, a few seconds apart (measured 1 Jan 2027 on Windows Server 2025 and 2022).
function Unname-Language {
  $t = Named-Tag
  if (-not $t) { return $true }
  if ($t -notmatch '^rhg-[A-Za-z]{4}$') { Remove-ItemProperty -Path $keys[0] -Name 'NamedLanguage' -ErrorAction SilentlyContinue; return $true }
  if (-not (Is-Administrator)) { Log 'language name: not run as administrator, definition left in place'; return $false }
  $ps = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
  $try = "try { Add-Type -AssemblyName sysglobl; [Globalization.CultureAndRegionInfoBuilder]::Unregister('$t'); exit 0 } " +
         "catch { if (`$_.Exception.InnerException -is [ArgumentException] -and `$_.Exception.InnerException.Message -notlike '*parent*') { exit 3 }; [Console]::Out.WriteLine(`$_.Exception.Message); exit 1 }"
  $said = ''
  foreach ($round in 1..5) {
    $said = (& $ps -NoProfile -NonInteractive -Command $try 2>&1 | Out-String).Trim()
    if ($LASTEXITCODE -eq 0) { Log "language name: definition of [$t] taken out"; break }
    if ($LASTEXITCODE -eq 3) { Log "language name: no definition of [$t] was there"; break }
    Start-Sleep -Seconds 3
  }
  if ($LASTEXITCODE -ne 0 -and $LASTEXITCODE -ne 3) { Log "language name: definition of [$t] not taken out: $said"; return $false }
  Remove-ItemProperty -Path $keys[0] -Name 'NamedLanguage' -ErrorAction SilentlyContinue
  return $true
}
# Removal: the keyboard comes off the Rohingya entry of the person's list, and the entry goes when nothing else stands on it.
function Remove-Language {
  $list = Get-WinUserLanguageList
  $lang = Rohingya $list
  if ($lang) {
    foreach ($t in @($lang.InputMethodTips | Where-Object { $_ -like "*$clsid*" })) { [void]$lang.InputMethodTips.Remove($t) }
    # Windows may leave its plain US keyboard on the entry; a Rohingya entry holding nothing else goes with ours.
    $rest = @($lang.InputMethodTips | Where-Object { $_ -notmatch '^[0-9A-Fa-f]{4}:00000409$' })
    if ($rest.Count -eq 0) { [void]$list.Remove($lang) }
  }
  [void](Remove-Strays $list)
  if ($list.Count -gt 0) { Set-WinUserLanguageList $list -Force }
}

if ($Name)   { if (Name-Language $Name) { exit 0 } else { exit 1 } }
if ($Unname) { if (Unname-Language) { exit 0 } else { exit 1 } }

try {
  $mode = $(if ($Remove) {'remove'} elseif ($User) {'user'} else {'install'})
  Log ("---- {0} (PowerShell {1}, 64-bit process: {2}, user {3})" -f $mode, $PSVersionTable.PSVersion, [Environment]::Is64BitProcess, [Environment]::UserName)
  State 'before'
  if (-not $Remove) { Clear-OurOverride }

  if ($Remove) {
    # Each step runs whatever the one before it did: the name goes whatever the list commands do (Windows lets it
    # go only once the language is off the list), and the keyboard files are always unregistered.
    try { Remove-Language } catch { Log ("removing the language: " + $_) }
    try { [void](Unname-Language) } catch { Log ("removing the language name: " + $_) }
    try { Clear-OurOverride } catch { Log ("clearing the override: " + $_) }
    Unregister-Dlls
    State 'after'; Log 'removed'; exit 0
  }
  if ($User) { Log 'sign-in: handled by RLIRohingyaPhoneticAddLanguage.exe'; exit 0 }

  # Setup (administrator). 1. Register the keyboard over any earlier registration. It is not taken away first:
  #    open programs (Windows search among them) are using it, and taking it away under them made them close, and
  #    took it out of the person's keyboard list. Registering again updates the file path and settings in place.
  #    The keyboard is registered under each number Windows may lend (tip.cpp) and switched on by default under
  #    0x2000, the first one Windows lends; the language helper adds it under the number Rohingya really got.
  $id = 0x2000
  Set-LangId $id
  Register-Dlls
  # 2. Off English (United States), where 2.0.4 to 2.0.13 put it. The language helper adds it under its own
  #    language next and reads the list back.
  try { Remove-FromEnglish } catch { Log ("English: " + $_) }
  State 'after'
  Mark-Ready
  Log ("registered, tip {0}" -f (Tip $id)); exit 0
} catch { Log ("error: " + $_); State 'error'; exit 1 }
