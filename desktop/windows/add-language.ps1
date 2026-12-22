# Puts RLI Rohingya Phonetic in the person's Windows keyboard list, under English (United States), so it is ready
# to use right after Setup with nothing to select by hand (Windows has no name for Rohingya and would show
# "Private use (qaa-Latn)"). English stays first and stays the default keyboard.
# Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute. No network; nothing typed is read here.
# Logs: %TEMP%\RLIRohingyaPhonetic-setup.log and %ProgramData%\RLI Rohingya Phonetic\setup.log.
#
#   -Dir <folder>          run by Setup (administrator): registers the keyboard files and puts the keyboard on English
#   -Dir <folder> -User    run at sign-in for each user (no administrator rights needed), once per user
#   -Dir <folder> -Remove  run by the uninstaller
# After this script, Setup runs RLIRohingyaPhoneticAddLanguage.exe, which uses Windows' own functions to add the
# keyboard and checks the list again (see addlang.cpp). Last resort, only if Windows refuses English (United States):
# the keyboard's own language (a "transient" number 0x2000/0x2400/0x2800/0x2C00 lent per user, shown by Windows as
# "Private use"), which is what version 2.0.0 did and always reached the list.
param([string]$Dir, [switch]$Remove, [switch]$User)
$ErrorActionPreference = 'Stop'
$tag   = 'rhg-Rohg'
$clsid = '{B9D4760F-4C07-44E5-86C5-54B783A942D2}'
$prof  = '{0BF6E755-2B23-405A-9AD0-885B6636A4AB}'
$transient = @(0x2000, 0x2400, 0x2800, 0x2C00)
$keys  = @('HKLM:\Software\Rohingya Language Institute\RLI Rohingya Phonetic',
           'HKLM:\Software\WOW6432Node\Rohingya Language Institute\RLI Rohingya Phonetic')
$ukey  = 'HKCU:\Software\Rohingya Language Institute\RLI Rohingya Phonetic'
$dll64 = Join-Path $Dir 'RLIRohingyaPhonetic-x86_64.dll'
$dll32 = Join-Path $Dir 'RLIRohingyaPhonetic-i686.dll'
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
}
function Unregister-Dlls { [void](RegSvr $reg64 $dll64 -Unregister); [void](RegSvr $reg32 $dll32 -Unregister) }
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
# The keyboard sits under English (United States), because Windows has no name for Rohingya
# and showed "Private use (qaa-Latn)". Our keyboard is taken off every other language, and a Rohingya or
# "Private use" language that is left with nothing but Windows' placeholder keyboard is taken away too.
function Remove-Elsewhere($list) {
  $changed = $false
  foreach ($l in @($list)) {
    if ($l.LanguageTag -eq 'en-US') { continue }
    $mine = @($l.InputMethodTips | Where-Object { $_ -like "*$clsid*" })
    if ($mine.Count -eq 0) { continue }
    foreach ($t in $mine) { [void]$l.InputMethodTips.Remove($t) }
    $rest = @($l.InputMethodTips | Where-Object { $_ -notmatch '^(2000|2400|2800|2C00):0000(2000|2400|2800|2C00)$' })
    if ($rest.Count -eq 0 -and ($l.LanguageTag -like 'rhg*' -or $l.LanguageTag -like 'qaa*')) { [void]$list.Remove($l); Log ("removed language {0}" -f $l.LanguageTag) }
    elseif ($l.InputMethodTips.Count -eq 0) { [void]$list.Remove($l); Log ("removed language {0}" -f $l.LanguageTag) }
    $changed = $true
    Log ("removed our keyboard from {0}" -f $l.LanguageTag)
  }
  return $changed
}
function Set-LangId($id) { foreach ($k in $keys) { New-Item -Path $k -Force | Out-Null; New-ItemProperty -Path $k -Name 'LangId' -PropertyType DWord -Value $id -Force | Out-Null } }
# English stays first. Returns $true when the list read back has it under English (United States).
function Put-Home {
  $list = Get-WinUserLanguageList
  if (Remove-Elsewhere $list) { Set-WinUserLanguageList $list -Force }
  return (Put-English)
}
# Rohingya in the list, and the number Windows lent it (User Profile value first, then its placeholder keyboard).
function Ensure-Language {
  $list = Get-WinUserLanguageList
  if (Remove-Strays $list) { Set-WinUserLanguageList $list -Force; $list = Get-WinUserLanguageList }
  $lang = Rohingya $list
  if (-not $lang) {
    $list.Add($tag); Set-WinUserLanguageList $list -Force
    $list = Get-WinUserLanguageList; $lang = Rohingya $list
    if (-not $lang) {   # some Windows versions only keep the plain language code
      Log "$tag was not kept by Windows, trying rhg"
      $list.Add('rhg'); Set-WinUserLanguageList $list -Force
      $list = Get-WinUserLanguageList; $lang = Rohingya $list
    }
  }
  if (-not $lang) { throw "Windows did not add $tag to the language list" }
  $id = 0
  for ($i = 0; $i -lt 10 -and -not $id; $i++) {
    $p = "$uprof\$($lang.LanguageTag)"
    if (Test-Path $p) { $v = (Get-ItemProperty $p -ErrorAction SilentlyContinue).TransientLangId; if ($v) { $id = [int]$v } }
    if (-not $id) {
      foreach ($t in $lang.InputMethodTips) { if ($t -match '^([0-9A-Fa-f]{4}):') { $id = [Convert]::ToInt32($Matches[1], 16); break } }
    }
    if (-not $id) { Start-Sleep -Milliseconds 500; $lang = Rohingya (Get-WinUserLanguageList) }
  }
  if (-not $id) {
    try { $c = [Globalization.CultureInfo]::GetCultureInfo($lang.LanguageTag); if ($c.LCID -and $c.LCID -ne 0x1000 -and $c.LCID -ne 0x7F) { $id = $c.LCID -band 0xFFFF } } catch {}
  }
  if (-not $id) { throw "Windows gave $($lang.LanguageTag) no language number" }
  Log ("language {0}, number 0x{1:X4}" -f $lang.LanguageTag, $id)
  return $id
}
# Switch the keyboard on for Rohingya: ours is added first, then Windows' placeholder keyboard is taken away.
function Put-Keyboard($id) {
  $tip = Tip $id
  $list = Get-WinUserLanguageList
  $lang = Rohingya $list
  if (-not ($lang.InputMethodTips -contains $tip)) { $lang.InputMethodTips.Add($tip) }
  foreach ($t in @($lang.InputMethodTips)) { if ($t -ne $tip) { [void]$lang.InputMethodTips.Remove($t) } }
  Set-WinUserLanguageList $list -Force
  $lang = Rohingya (Get-WinUserLanguageList)
  return [bool]($lang -and (@($lang.InputMethodTips) -contains $tip))
}
# Fallback if this Windows will not keep Rohingya in the list: the keyboard goes on English (United States),
# like other Rohingya keyboards on Windows. Its name still shows as RLI Rohingya Phonetic.
function Put-English {
  $tip = Tip 0x0409
  $list = Get-WinUserLanguageList
  $en = $list | Where-Object { $_.LanguageTag -eq 'en-US' } | Select-Object -First 1
  if (-not $en) { $list.Add('en-US'); Set-WinUserLanguageList $list -Force; $list = Get-WinUserLanguageList; $en = $list | Where-Object { $_.LanguageTag -eq 'en-US' } | Select-Object -First 1 }
  if (-not ($en.InputMethodTips -contains $tip)) { $en.InputMethodTips.Add($tip) }
  Set-WinUserLanguageList $list -Force
  $en = (Get-WinUserLanguageList) | Where-Object { $_.LanguageTag -eq 'en-US' } | Select-Object -First 1
  $ok = [bool]($en -and (@($en.InputMethodTips) -contains $tip))
  Log ("fallback on English (United States): {0}" -f $(if ($ok) {'OK'} else {'FAILED'}))
  return $ok
}
# English stays first and the person's own default keyboard is kept. Version 2.0.3 made
# RLI Rohingya Phonetic the default keyboard; that setting is taken away again, so Windows uses its own default.
function Clear-OurOverride {
  try {
    $o = Get-WinDefaultInputMethodOverride
    if ($o -and ("$($o.InputMethodTip)" -like "*$clsid*")) { Remove-ItemProperty -Path $uprof -Name 'InputMethodOverride' -ErrorAction SilentlyContinue; Log 'default keyboard override of 2.0.3 removed' }
  } catch { Log ("override: " + $_) }
}
function Mark-Ready { New-Item -Path $ukey -Force | Out-Null; New-ItemProperty -Path $ukey -Name 'LanguageReady' -PropertyType DWord -Value 2 -Force | Out-Null }

try {
  $mode = $(if ($Remove) {'remove'} elseif ($User) {'user'} else {'install'})
  Log ("---- {0} (PowerShell {1}, 64-bit process: {2}, user {3})" -f $mode, $PSVersionTable.PSVersion, [Environment]::Is64BitProcess, [Environment]::UserName)
  State 'before'
  if (-not $Remove) { Clear-OurOverride }

  if ($Remove) {
    $list = Get-WinUserLanguageList
    $lang = Rohingya $list
    if ($lang) {
      foreach ($t in @($lang.InputMethodTips | Where-Object { $_ -like "*$clsid*" })) { [void]$lang.InputMethodTips.Remove($t) }
      if ($lang.InputMethodTips.Count -eq 0) { [void]$list.Remove($lang) }
    }
    [void](Remove-Strays $list)
    if ($list.Count -gt 0) { Set-WinUserLanguageList $list -Force }
    Clear-OurOverride
    Unregister-Dlls
    State 'after'; Log 'removed'; exit 0
  }

  if ($User) {
    # At sign-in: once per user. If the person later removes the keyboard, it is not added again.
    $done = (Get-ItemProperty $ukey -ErrorAction SilentlyContinue).LanguageReady
    if ($done -eq 2) { Log 'already set up for this user'; exit 0 }   # 1 = set up by 2.0.1-2.0.3 (own language): moved once
    $ok = $false
    for ($n = 1; $n -le 3 -and -not $ok; $n++) { try { $ok = Put-Home } catch { Log ("English: " + $_) }; if (-not $ok) { Start-Sleep -Seconds 1 } }
    if (-not $ok) {   # never end without the keyboard: the earlier route (its own language) as a last resort
      try { $id = Ensure-Language; $ok = Put-Keyboard $id } catch { Log ("Rohingya: " + $_) }
    }
    State 'after'
    if (-not $ok) { throw 'the keyboard could not be added for this user' }
    Mark-Ready; Log 'ready for this user'; exit 0
  }

  # Setup (administrator). 1. Take away an earlier registration and wait until it is gone.
  Unregister-Dlls
  # 2. Register the keyboard; it is switched on by default under English (United States) 0x0409 (tip.cpp).
  $id = 0x0409
  Set-LangId $id
  Register-Dlls
  # 3. Under English (United States), off every other language, and check by reading the list back.
  $ok = $false
  for ($n = 1; $n -le 3 -and -not $ok; $n++) {
    try { $ok = Put-Home } catch { Log ("attempt {0}: {1}" -f $n, $_) }
    if (-not $ok) { Log "attempt $n did not keep the keyboard"; Start-Sleep -Seconds 2 }
  }
  if (-not $ok) {
    # Never end without the keyboard: the earlier route (its own language; Windows may call it "Private use").
    Log 'English (United States) was not kept after 3 attempts: using its own language'
    try {
      $id = Ensure-Language; Set-LangId $id
      Unregister-Dlls; Register-Dlls; $ok = Put-Keyboard $id
    } catch { Log ("fallback: " + $_) }
  }
  State 'after'
  if (-not $ok) { throw 'the keyboard could not be added; it will be tried again when the person signs in' }
  Mark-Ready
  Log ("installed, tip {0}" -f (Tip $id)); exit 0
} catch { Log ("error: " + $_); State 'error'; exit 1 }
