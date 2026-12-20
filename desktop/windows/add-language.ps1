# Adds Rohingya (rhg-Rohg) to the user's languages and puts RLI Rohingya Phonetic on it.
# Run by the installer (as administrator, 64-bit PowerShell). Designed by Shofi Alom, Rohingya Language Institute.
# No network, nothing typed is read here. A log is written to %TEMP%\RLIRohingyaPhonetic-setup.log.
#
# Why this is careful: Windows has no fixed number (LANGID) for Rohingya, so it lends the language one of four
# "transient" numbers (0x2000, 0x2400, 0x2800, 0x2C00), stored per user under
# HKCU\Control Panel\International\User Profile\<tag>\TransientLangId. The keyboard must be registered under
# exactly that number. If it is registered under a number that no language in the list owns, Windows shows it
# under a made-up language "Private use (qaa-Latn)" instead of Rohingya (first test on a real PC, 19 Dec 2026).
param([string]$Dir, [switch]$Remove)
$ErrorActionPreference = 'Stop'
$tag   = 'rhg-Rohg'
$clsid = '{B9D4760F-4C07-44E5-86C5-54B783A942D2}'
$prof  = '{0BF6E755-2B23-405A-9AD0-885B6636A4AB}'
$keys  = @('HKLM:\Software\Rohingya Language Institute\RLI Rohingya Phonetic',
           'HKLM:\Software\WOW6432Node\Rohingya Language Institute\RLI Rohingya Phonetic')
$dll64 = Join-Path $Dir 'RLIRohingyaPhonetic-x86_64.dll'
$dll32 = Join-Path $Dir 'RLIRohingyaPhonetic-i686.dll'
$reg64 = Join-Path $env:SystemRoot 'System32\regsvr32.exe'
$reg32 = Join-Path $env:SystemRoot 'SysWOW64\regsvr32.exe'
$uprof = 'HKCU:\Control Panel\International\User Profile'
$log   = Join-Path $env:TEMP 'RLIRohingyaPhonetic-setup.log'
function Log($m) { Add-Content -Path $log -Value ("{0}  {1}" -f (Get-Date -Format s), $m) }
function State($when) {
  $all = Get-WinUserLanguageList
  foreach ($l in $all) { Log ("{0}: {1} tips={2}" -f $when, $l.LanguageTag, ($l.InputMethodTips -join ',')) }
  if (Test-Path $uprof) {
    foreach ($k in Get-ChildItem $uprof) {
      $t = (Get-ItemProperty $k.PSPath -ErrorAction SilentlyContinue).TransientLangId
      if ($t) { Log ("{0}: profile {1} TransientLangId=0x{2:X4}" -f $when, $k.PSChildName, $t) }
    }
  }
}
function Unregister-Dlls {
  & $reg64 /s /u $dll64
  if (Test-Path $reg32) { & $reg32 /s /u $dll32 }
}
# Our keyboard on any language other than Rohingya (for example the "qaa-Latn" left by version 2.0.0) is removed.
function Remove-Strays($list) {
  $changed = $false
  foreach ($l in @($list)) {
    if ($l.LanguageTag -eq $tag) { continue }
    $mine = @($l.InputMethodTips | Where-Object { $_ -like "*$clsid*" })
    if ($mine.Count -eq 0) { continue }
    foreach ($t in $mine) { [void]$l.InputMethodTips.Remove($t) }
    if ($l.InputMethodTips.Count -eq 0) { [void]$list.Remove($l) }
    $changed = $true
    Log ("removed our keyboard from {0}" -f $l.LanguageTag)
  }
  return $changed
}
function Rohingya($list) { $list | Where-Object { $_.LanguageTag -eq $tag -or $_.LanguageTag -like 'rhg*' } | Select-Object -First 1 }

try {
  Log ("---- {0} (PowerShell {1}, 64-bit process: {2}, user {3})" -f ($(if ($Remove) {'remove'} else {'install'})), $PSVersionTable.PSVersion, [Environment]::Is64BitProcess, [Environment]::UserName)
  State 'before'
  $list = Get-WinUserLanguageList
  if ($Remove) {
    $lang = Rohingya $list
    if ($lang) {
      $mine = @($lang.InputMethodTips | Where-Object { $_ -like "*$clsid*" })
      foreach ($t in $mine) { [void]$lang.InputMethodTips.Remove($t) }
      if ($lang.InputMethodTips.Count -eq 0) { [void]$list.Remove($lang) }
    }
    [void](Remove-Strays $list)
    if ($list.Count -gt 0) { Set-WinUserLanguageList $list -Force }
    Unregister-Dlls
    State 'after'; Log 'removed'; exit 0
  }

  # 1. Take away an earlier registration (it may be under a wrong number) and any stray placement.
  Unregister-Dlls
  if (Remove-Strays $list) { Set-WinUserLanguageList $list -Force; $list = Get-WinUserLanguageList }

  # 2. Make sure Rohingya is in the user's language list, so Windows lends it its number.
  $lang = Rohingya $list
  if (-not $lang) {
    $list.Add($tag); Set-WinUserLanguageList $list -Force
    $list = Get-WinUserLanguageList
    $lang = Rohingya $list
    if (-not $lang) {   # some Windows versions only take the plain language code
      Log "$tag was not kept by Windows, trying rhg"
      $list.Add('rhg'); Set-WinUserLanguageList $list -Force
      $list = Get-WinUserLanguageList
      $lang = Rohingya $list
    }
  }
  if (-not $lang) { throw "Windows did not add $tag to the language list" }
  $realTag = $lang.LanguageTag
  Log ("language in list: {0}" -f $realTag)

  # 3. Read the number Windows gave this language: the User Profile value is the authority,
  #    then the placeholder keyboard Windows put on it, then the language's own LCID.
  $langid = 0
  $p = "$uprof\$realTag"
  if (Test-Path $p) { $v = (Get-ItemProperty $p -ErrorAction SilentlyContinue).TransientLangId; if ($v) { $langid = [int]$v } }
  if (-not $langid) {
    foreach ($t in $lang.InputMethodTips) { if ($t -match '^([0-9A-Fa-f]{4}):') { $langid = [Convert]::ToInt32($Matches[1], 16); break } }
  }
  if (-not $langid) {
    try { $c = [Globalization.CultureInfo]::GetCultureInfo($realTag); if ($c.LCID -and $c.LCID -ne 0x1000 -and $c.LCID -ne 0x7F) { $langid = $c.LCID -band 0xFFFF } } catch {}
  }
  if (-not $langid) { throw "Windows gave $realTag no language number" }
  Log ("language number: 0x{0:X4}" -f $langid)
  foreach ($k in $keys) {
    New-Item -Path $k -Force | Out-Null
    New-ItemProperty -Path $k -Name 'LangId' -PropertyType DWord -Value $langid -Force | Out-Null
  }

  # 4. Register the keyboard under that number (64-bit and 32-bit apps).
  & $reg64 /s $dll64
  if ($LASTEXITCODE) { throw "regsvr32 (64-bit) failed: $LASTEXITCODE" }
  if (Test-Path $reg32) { & $reg32 /s $dll32 }

  # 5. Put it on Rohingya. Our keyboard is added first, then Windows' placeholder keyboard is taken away.
  $tip = ('{0:X4}:{1}{2}' -f $langid, $clsid, $prof)
  $list = Get-WinUserLanguageList
  $lang = Rohingya $list
  foreach ($t in @($lang.InputMethodTips)) { if ($t -ne $tip) { [void]$lang.InputMethodTips.Remove($t) } }
  if (-not ($lang.InputMethodTips -contains $tip)) { $lang.InputMethodTips.Add($tip) }
  Set-WinUserLanguageList $list -Force

  # 6. Check: the keyboard must now sit on Rohingya and on nothing else.
  $list = Get-WinUserLanguageList
  $lang = Rohingya $list
  $ok = $lang -and (@($lang.InputMethodTips) -contains $tip)
  if (Remove-Strays $list) { Set-WinUserLanguageList $list -Force }
  State 'after'
  if (-not $ok) { throw "the keyboard is not on $realTag after setup (tip $tip)" }
  Log ("installed, language {0}, tip {1}" -f $realTag, $tip)
} catch { Log ("error: " + $_); State 'error'; exit 1 }
