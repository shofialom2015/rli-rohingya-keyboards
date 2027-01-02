# Installs the Windows Setup silently on a clean PC (the GitHub build machine), checks what it put there, then removes
# it again and checks that it is gone. Run as administrator:
#   pwsh -File check-install.ps1 -Setup <Setup.exe> -Version 2.0.21 [-RequireSignature]
param(
  [Parameter(Mandatory)][string]$Setup,
  [Parameter(Mandatory)][string]$Version,
  [switch]$RequireSignature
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
function SignedOk([string]$file) { (Get-AuthenticodeSignature -FilePath $file).Status -eq 'Valid' }

$Setup = (Resolve-Path $Setup).Path
$dir = Join-Path $env:ProgramFiles 'Rohingya Language Institute\RLI Rohingya Phonetic'
$uninstallKey = 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\RLIRohingyaPhonetic'
$clsid = '{B9D4760F-4C07-44E5-86C5-54B783A942D2}'
$programs = 'RLIRohingyaPhonetic-x86_64.dll', 'RLIRohingyaPhonetic-i686.dll', 'RLIRohingyaPhoneticSettings.exe', 'RLIRohingyaPhoneticAddLanguage.exe', 'Uninstall.exe'
if ($env:PROCESSOR_ARCHITECTURE -eq 'ARM64') { $programs += 'RLIRohingyaPhonetic-aarch64.dll' }

if ($RequireSignature) { Check (SignedOk $Setup) 'Setup has a valid signature' }
Check ((RunAndWait $Setup @('/S') 180) -eq 0) 'silent install finished without an error'

foreach ($f in $programs) {
  $path = Join-Path $dir $f
  $there = Test-Path $path
  Check $there "$f is installed"
  if (-not $there) { continue }
  $info = (Get-Item $path).VersionInfo
  Check ($info.ProductName -eq 'Rohingya Phonetic Keyboard' -and $info.ProductVersion -eq $Version) "$f carries the product name and version $Version"
  if ($RequireSignature) { Check (SignedOk $path) "$f has a valid signature" }
}
$entry = Get-ItemProperty $uninstallKey -ErrorAction SilentlyContinue
Check ($null -ne $entry -and $entry.DisplayVersion -eq $Version) "Installed apps lists version $Version"
Check (Test-Path "HKLM:\Software\Classes\CLSID\$clsid\InprocServer32") 'the 64-bit keyboard is registered'
Check (Test-Path "HKLM:\Software\Classes\WOW6432Node\CLSID\$clsid\InprocServer32") 'the 32-bit keyboard is registered'
Check (Test-Path (Join-Path $env:windir 'Fonts\RLISans-Regular.ttf')) 'the font is installed'

$log = Join-Path $env:ProgramData 'RLI Rohingya Phonetic\setup.log'
if (Test-Path $log) { Write-Host '---- setup.log'; Get-Content $log | Write-Host; Write-Host '----' }

if (Test-Path (Join-Path $dir 'Uninstall.exe')) {
  # The uninstaller copies itself to a temporary folder and returns at once, so wait for its last step.
  [void](RunAndWait (Join-Path $dir 'Uninstall.exe') @('/S') 60)
  for ($i = 0; $i -lt 60 -and (Test-Path $uninstallKey); $i++) { Start-Sleep -Seconds 1 }
  Check (-not (Test-Path $uninstallKey)) 'uninstall removed the Installed apps entry'
  Check (-not (Test-Path "HKLM:\Software\Classes\CLSID\$clsid")) 'uninstall removed the 64-bit registration'
  # A keyboard file that an open program still uses is removed at the next restart, so only report what is left.
  if (Test-Path $dir) { Write-Host 'Left until the next restart:'; Get-ChildItem $dir | ForEach-Object { Write-Host "  $($_.Name)" } }
}
if ($failed) { Write-Host "$failed check(s) failed"; exit 1 }
Write-Host 'All checks passed'
