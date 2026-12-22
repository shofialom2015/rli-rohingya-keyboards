# RLI Rohingya Phonetic: sign everything and build the signed Setup on a Windows PC.
# Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute. No secret is stored in this file.
#
# Works with any code-signing certificate that Windows can see: Certum SimplySign (cloud, through SimplySign Desktop),
# a USB token, or SSL.com eSigner CKA. Run it in PowerShell from the "windows" folder of the signing kit:
#     powershell -ExecutionPolicy Bypass -File sign\sign-release.ps1                  (uses the one code-signing certificate)
#     powershell -ExecutionPolicy Bypass -File sign\sign-release.ps1 -Thumbprint AB12... (a certificate by thumbprint)
# Needs: signtool.exe (Windows SDK: winget install Microsoft.WindowsSDK.10.0.26100) and NSIS (winget install NSIS.NSIS).
# Signs, all SHA-256 with an RFC 3161 timestamp: both keyboard files, the Settings app, the NSIS helper files that run
# during setup (System, nsExec, nsDialogs), the uninstaller and Setup.exe. The Microsoft Store needs every program
# file in the installer signed.
param([string]$Thumbprint = '', [string]$Timestamp = 'http://time.certum.pl')
$ErrorActionPreference = 'Stop'
Set-Location (Split-Path $PSScriptRoot -Parent)

function Find-Tool($name, $globs) {
  $c = Get-Command $name -ErrorAction SilentlyContinue
  if ($c) { return $c.Source }
  foreach ($g in $globs) { $f = Get-ChildItem $g -ErrorAction SilentlyContinue | Sort-Object FullName -Descending | Select-Object -First 1; if ($f) { return $f.FullName } }
  throw "$name was not found. See the top of this file for how to install it."
}
$signtool = Find-Tool 'signtool.exe' @("${env:ProgramFiles(x86)}\Windows Kits\10\bin\*\x64\signtool.exe")
$makensis = Find-Tool 'makensis.exe' @("${env:ProgramFiles(x86)}\NSIS\makensis.exe", "$env:ProgramFiles\NSIS\makensis.exe")
$nsisDir = Split-Path $makensis -Parent

# Pick the certificate. With SimplySign, open SimplySign Desktop and connect (code from the phone app) first.
if (-not $Thumbprint) {
  $now = Get-Date
  $certs = @(Get-ChildItem Cert:\CurrentUser\My -CodeSigningCert | Where-Object { $_.NotAfter -gt $now -and $_.NotBefore -lt $now })
  if ($certs.Count -eq 0) { throw 'No code-signing certificate found. Connect SimplySign Desktop (or plug in the token) and run again.' }
  if ($certs.Count -gt 1) {
    $certs | ForEach-Object { Write-Host ("  " + $_.Thumbprint + "  " + $_.Subject + "  valid to " + $_.NotAfter) }
    throw 'More than one code-signing certificate: run again with -Thumbprint and one of the numbers above.'
  }
  $Thumbprint = $certs[0].Thumbprint
}
$cert = Get-Item "Cert:\CurrentUser\My\$Thumbprint" -ErrorAction SilentlyContinue
if (-not $cert) { throw "Certificate $Thumbprint is not in the current user's certificate store." }
Write-Host ("Signing with: " + $cert.Subject + "  (valid to " + $cert.NotAfter + ")")

$url = 'https://www.rohingyalanguageinstitute.org'
function Sign-File($f) {
  & $signtool sign /fd SHA256 /tr $Timestamp /td SHA256 /sha1 $Thumbprint /d 'RLI Rohingya Phonetic' /du $url $f
  if ($LASTEXITCODE) { throw "signing failed: $f" }
  & $signtool verify /pa /q $f
  if ($LASTEXITCODE) { throw "signature check failed: $f" }
  Write-Host "signed and checked: $f"
}

# 1. Program files that are installed
foreach ($f in @('out\RLIRohingyaPhonetic-x86_64.dll', 'out\RLIRohingyaPhonetic-i686.dll', 'out\RLIRohingyaPhoneticSettings.exe')) { Sign-File (Resolve-Path $f) }

# 2. NSIS helper files that Setup unpacks and runs: signed copies, used instead of NSIS's own
$plug = Join-Path (Get-Location) 'out\plugins'
New-Item -ItemType Directory -Force -Path $plug | Out-Null
foreach ($p in @('System.dll', 'nsExec.dll', 'nsDialogs.dll')) {
  Copy-Item (Join-Path $nsisDir "Plugins\x86-unicode\$p") (Join-Path $plug $p) -Force
  Sign-File (Join-Path $plug $p)
}

# 3. Setup: NSIS signs the uninstaller while it builds, then Setup itself, through this one-line helper
$helper = Join-Path $env:TEMP 'rli-sign-one.cmd'
Set-Content -Path $helper -Encoding ASCII -Value "@""$signtool"" sign /fd SHA256 /tr $Timestamp /td SHA256 /sha1 $Thumbprint /d ""RLI Rohingya Phonetic"" /du $url %1"
& $makensis "-X!addplugindir /x86-unicode `"$plug`"" "-DSIGN=`"$helper`"" installer.nsi
$built = $LASTEXITCODE
Remove-Item $helper
if ($built) { throw 'building Setup failed' }
$setup = Resolve-Path 'out\RLI-Rohingya-Phonetic-2.0.0-Windows-Setup.exe'
& $signtool verify /pa /v $setup
if ($LASTEXITCODE) { throw 'Setup signature check failed' }
Write-Host ''
Write-Host "Signed Setup: $setup"
Write-Host ("SHA-256: " + (Get-FileHash $setup -Algorithm SHA256).Hash)
