# Clean-computer test of a signed Windows Setup on GitHub's fresh Windows machine.
#   pwsh -File check-release.ps1 -Setup <Setup.exe> -Version 2.0.21 [-Before <older Setup.exe>] [-TypingTest <tsftest.exe>]
# With -Before the older version is installed first, so the run is an upgrade. The Setup is removed again at the end.
param(
  [Parameter(Mandatory)][string]$Setup,
  [Parameter(Mandatory)][string]$Version,
  [string]$Before,
  [string]$TypingTest
)
$ErrorActionPreference = 'Stop'
$failed = 0
function Check([bool]$ok, [string]$what) {
  if ($ok) { Write-Host "PASS  $what" } else { Write-Host "FAIL  $what"; $script:failed++ }
}
function RunAndWait([string]$file, [string[]]$arguments, [int]$seconds) {
  $p = Start-Process -FilePath $file -ArgumentList $arguments -PassThru
  if (-not $p.WaitForExit($seconds * 1000)) { $p.Kill(); throw "$file did not finish in $seconds seconds" }
  return $p.ExitCode
}
function Signature([string]$file) { Get-AuthenticodeSignature -FilePath $file }
# Windows PowerShell answers this on every Windows version; PowerShell 7 cannot on Windows Server 2022.
function LanguageList {
  $ask = 'foreach ($l in (Get-WinUserLanguageList)) { $l.LanguageTag + [char]124 + ($l.InputMethodTips -join [char]32) }'
  $encoded = [Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($ask))
  powershell.exe -NoProfile -EncodedCommand $encoded |
    ForEach-Object { $tag, $tips = $_.Split('|', 2); [pscustomobject]@{ LanguageTag = $tag; Tips = $tips } }
}
function Entries {
  $roots = 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall', 'HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall'
  Get-ChildItem $roots -ErrorAction SilentlyContinue | Get-ItemProperty | Where-Object { $_.DisplayName -like '*Rohingya*' }
}

$os = Get-CimInstance Win32_OperatingSystem
Write-Host "Windows: $($os.Caption) $($os.Version), $env:PROCESSOR_ARCHITECTURE"
$Setup = (Resolve-Path $Setup).Path
$dir = Join-Path $env:ProgramFiles 'Rohingya Language Institute\RLI Rohingya Phonetic'
$uninstallKey = 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\RLIRohingyaPhonetic'
$clsid = '{B9D4760F-4C07-44E5-86C5-54B783A942D2}'
$programs = 'RLIRohingyaPhonetic-x86_64.dll', 'RLIRohingyaPhonetic-i686.dll', 'RLIRohingyaPhoneticSettings.exe', 'RLIRohingyaPhoneticAddLanguage.exe', 'Uninstall.exe'
$versioned = $programs | Where-Object { $_ -ne 'Uninstall.exe' }

Check (@(Entries).Count -eq 0) 'the machine starts without the keyboard'
Check (-not (Test-Path (Join-Path $env:windir 'Fonts\RLISans-Regular.ttf'))) 'the machine starts without the font'

if ($Before) {
  $Before = (Resolve-Path $Before).Path
  Check ((RunAndWait $Before @('/S') 180) -eq 0) 'the earlier version installed without an error'
  $old = @(Entries)
  Write-Host "Before the upgrade: $($old.Count) entry: $($old.DisplayName) $($old.DisplayVersion)"
  if ($TypingTest) {
    # For comparison only: the same key presses on the earlier version (its design differs in two keys).
    Write-Host 'Typing on the earlier version:'
    & (Resolve-Path $TypingTest).Path | ForEach-Object { Write-Host "  $_" }
  }
}

$sig = Signature $Setup
Write-Host "Setup signature: $($sig.Status), $($sig.SignerCertificate.Subject)"
Check ($sig.Status -eq 'Valid') 'Setup has a valid signature'
Check ($sig.SignerCertificate.Subject -like '*Shofi Alom*') 'Setup is signed by Shofi Alom'
Check ((RunAndWait $Setup @('/S') 180) -eq 0) 'silent install finished without an error'

foreach ($f in $programs) {
  $path = Join-Path $dir $f
  $there = Test-Path $path
  Check $there "$f is installed"
  if (-not $there) { continue }
  Check ((Signature $path).Status -eq 'Valid') "$f has a valid signature"
  if ($versioned -contains $f) {
    $info = (Get-Item $path).VersionInfo
    Check ($info.ProductName -eq 'Rohingya Phonetic Keyboard' -and $info.ProductVersion -eq $Version) "$f carries the product name and version $Version"
    Check ($info.CompanyName -like '*Shofi Alom*' -or $info.LegalCopyright -like '*Shofi Alom*') "$f names its publisher"
  }
}
$all = @(Entries)
Check ($all.Count -eq 1) "Installed apps has one entry for the keyboard (found $($all.Count))"
$entry = Get-ItemProperty $uninstallKey -ErrorAction SilentlyContinue
Check ($null -ne $entry -and $entry.DisplayVersion -eq $Version) "Installed apps lists version $Version"
Check ($null -ne $entry -and $entry.DisplayName -eq 'Rohingya Phonetic Keyboard') "Installed apps shows the name Rohingya Phonetic Keyboard (found '$($entry.DisplayName)')"
Check ($null -ne $entry -and $entry.Publisher -eq 'Shofi Alom') "Installed apps shows the publisher Shofi Alom (found '$($entry.Publisher)')"
Check (Test-Path "HKLM:\Software\Classes\CLSID\$clsid\InprocServer32") 'the 64-bit keyboard is registered'
Check (Test-Path "HKLM:\Software\Classes\WOW6432Node\CLSID\$clsid\InprocServer32") 'the 32-bit keyboard is registered'
Check (Test-Path (Join-Path $env:windir 'Fonts\RLISans-Regular.ttf')) 'the font is installed'
$menu = Join-Path $env:ProgramData 'Microsoft\Windows\Start Menu\Programs'
$shortcuts = @(Get-ChildItem $menu -Recurse -Filter '*Rohingya*.lnk' -ErrorAction SilentlyContinue)
Write-Host "Start menu: $($shortcuts.Name -join ', ')"
Check ($shortcuts.Count -eq 1 -and $shortcuts[0].BaseName -eq 'Rohingya Phonetic Keyboard Settings') 'the Start menu has one shortcut, under the new name'

$list = @(LanguageList)
$list | ForEach-Object { Write-Host "Language list: $($_.LanguageTag)  $($_.Tips)" }
Check (@($list | Where-Object { $_.Tips -match 'B9D4760F' }).Count -eq 1) 'the keyboard is in the language list once'
Check ($list[0].LanguageTag -like 'en*') 'English stays the first language'

$log = Join-Path $env:ProgramData 'RLI Rohingya Phonetic\setup.log'
if (Test-Path $log) { Write-Host '---- setup.log'; Get-Content $log | Write-Host; Write-Host '----' }

if ($TypingTest) {
  & (Resolve-Path $TypingTest).Path | ForEach-Object { Write-Host "  $_" }
  $typed = $LASTEXITCODE
  Check ($typed -eq 0) "real key presses give the Rohingya text of the design (test program ended with $typed)"
}

if (Test-Path (Join-Path $dir 'Uninstall.exe')) {
  # The uninstaller copies itself to a temporary folder and returns at once, so wait for its last step.
  [void](RunAndWait (Join-Path $dir 'Uninstall.exe') @('/S') 60)
  for ($i = 0; $i -lt 60 -and (Test-Path $uninstallKey); $i++) { Start-Sleep -Seconds 1 }
  Check (@(Entries).Count -eq 0) 'uninstall removed the Installed apps entry'
  Check (-not (Test-Path "HKLM:\Software\Classes\CLSID\$clsid")) 'uninstall removed the 64-bit registration'
  Check (@(LanguageList | Where-Object { $_.Tips -match 'B9D4760F' }).Count -eq 0) 'uninstall took the keyboard out of the language list'
  if (Test-Path $dir) { Write-Host 'Left until the next restart:'; Get-ChildItem $dir | ForEach-Object { Write-Host "  $($_.Name)" } }
}
if ($failed) { Write-Host "$failed check(s) failed"; exit 1 }
Write-Host 'All checks passed'
