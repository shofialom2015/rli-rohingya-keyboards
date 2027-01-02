# Whole-Windows check of a candidate Setup on a fresh Windows machine: installs it, reads what Windows now holds,
# types with it, takes pictures of the keyboard list, removes it and reads the machine again.
#   pwsh -File candidate-check.ps1 -Setup <Setup.exe> -Version 2.0.21 [-Before <older Setup.exe>] [-TypingTest <tsftest.exe>]
#                                  [-Pictures <folder>] [-FontTest <dwfallback.exe>] [-Unsigned]
# With -Before the older version is installed first, so the run is an upgrade. -Unsigned is for a candidate that has
# not been signed yet: the signature checks are then reported as NOT TESTED, never as passed.
# Every line of the result starts with PASS, FAIL or NOT TESTED; the last line gives the counts.
param(
  [Parameter(Mandatory)][string]$Setup,
  [Parameter(Mandatory)][string]$Version,
  [string]$Before,
  [string]$TypingTest,
  [string]$ArmTypingTest,
  [string]$ForeignFont,
  [switch]$Twice,
  [switch]$MarkOnly,
  [string]$ReplaceAfter,
  [switch]$HoldFont,
  [string]$Pictures,
  [string]$FontTest,
  [switch]$Unsigned
)
$ErrorActionPreference = 'Stop'
$passed = 0; $failed = 0; $untested = 0
function Check([bool]$ok, [string]$what) {
  if ($ok) { Write-Host "PASS  $what"; $script:passed++ } else { Write-Host "FAIL  $what"; $script:failed++ }
}
function NotTested([string]$what) { Write-Host "NOT TESTED  $what"; $script:untested++ }
function RunAndWait([string]$file, [string[]]$arguments, [int]$seconds) {
  $p = Start-Process -FilePath $file -ArgumentList $arguments -PassThru
  if (-not $p.WaitForExit($seconds * 1000)) { $p.Kill(); throw "$file did not finish in $seconds seconds" }
  return $p.ExitCode
}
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

$clsid = '{B9D4760F-4C07-44E5-86C5-54B783A942D2}'
$profileId = '{0BF6E755-2B23-405A-9AD0-885B6636A4AB}'
$fontBox = 'RLI.RohingyaFontBox'

# Every record of the Windows text framework and of the keyboard layouts that belongs to someone else, as text.
# Keys that name this keyboard's class are left out: they are ours to add and to remove.
function OthersRecords {
  $roots = 'HKLM\SOFTWARE\Microsoft\CTF\TIP', 'HKLM\SOFTWARE\WOW6432Node\Microsoft\CTF\TIP', 'HKCU\Software\Microsoft\CTF\TIP',
           'HKLM\SYSTEM\CurrentControlSet\Control\Keyboard Layouts'
  $lines = New-Object Collections.Generic.List[string]
  foreach ($root in $roots) {
    $ours = $false
    foreach ($line in (& reg.exe query $root /s 2>$null)) {
      if ($line -match '^HKEY_') { $ours = $line -like "*$clsid*" }
      if (-not $ours -and $line.Trim()) { $lines.Add($line) }
    }
  }
  return $lines
}
function OthersInList { @(LanguageList | Where-Object { $_.LanguageTag -notlike 'rhg*' -and $_.LanguageTag -notlike 'qaa*' } |
  ForEach-Object { "$($_.LanguageTag)|$((($_.Tips -split ' ') | Where-Object { $_ -and $_ -notmatch 'B9D4760F' }) -join ' ')" }) }
function Changed($before, $after) { @(Compare-Object @($before) @($after) | ForEach-Object { "$($_.SideIndicator) $($_.InputObject)" }) }

function Picture([string]$name) {
  if (-not $Pictures) { return }
  Add-Type -AssemblyName System.Windows.Forms, System.Drawing
  $area = [Windows.Forms.Screen]::PrimaryScreen.Bounds
  $shot = New-Object Drawing.Bitmap $area.Width, $area.Height
  $g = [Drawing.Graphics]::FromImage($shot)
  $g.CopyFromScreen($area.Location, [Drawing.Point]::Empty, $area.Size)
  $shot.Save((Join-Path $Pictures "$name.png"), [Drawing.Imaging.ImageFormat]::Png)
  # Also as text in the log, so that the picture can be read where the stored files cannot be fetched.
  $file = Join-Path $Pictures "$name.jpg"
  $codec = [Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object { $_.MimeType -eq 'image/jpeg' }
  $quality = New-Object Drawing.Imaging.EncoderParameters 1
  $quality.Param[0] = New-Object Drawing.Imaging.EncoderParameter ([Drawing.Imaging.Encoder]::Quality), 60L
  $shot.Save($file, $codec, $quality)
  $g.Dispose(); $shot.Dispose()
  Write-Host "PICTURE $name $($area.Width)x$($area.Height) begins"
  Write-Host ([Convert]::ToBase64String([IO.File]::ReadAllBytes($file), 'InsertLineBreaks'))
  Write-Host "PICTURE $name ends"
}
# Pictures of the Settings page of languages and of the list that the Windows key + Space opens.
function ListPictures([string]$name) {
  if (-not $Pictures) { return }
  Start-Process 'ms-settings:regionlanguage'
  Start-Sleep -Seconds 25
  Picture "$name-settings"
  Add-Type -Namespace Candidate -Name Keys -MemberDefinition '[DllImport("user32.dll")] public static extern void keybd_event(byte vk, byte scan, uint flags, System.UIntPtr extra);'
  [Candidate.Keys]::keybd_event(0x5B, 0, 0, [UIntPtr]::Zero); [Candidate.Keys]::keybd_event(0x20, 0, 0, [UIntPtr]::Zero)
  Start-Sleep -Milliseconds 200
  [Candidate.Keys]::keybd_event(0x20, 0, 2, [UIntPtr]::Zero)
  Start-Sleep -Seconds 2
  Picture "$name-list"
  [Candidate.Keys]::keybd_event(0x5B, 0, 2, [UIntPtr]::Zero)
  Start-Sleep -Seconds 1
  Get-Process SystemSettings -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
}

$os = Get-CimInstance Win32_OperatingSystem
Write-Host "Windows: $($os.Caption) $($os.Version), $env:PROCESSOR_ARCHITECTURE"
$Setup = (Resolve-Path $Setup).Path
if ($Pictures) { New-Item -ItemType Directory -Force $Pictures | Out-Null; $Pictures = (Resolve-Path $Pictures).Path }
$dir = Join-Path $env:ProgramFiles 'Rohingya Language Institute\RLI Rohingya Phonetic'
$uninstallKey = 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Uninstall\RLIRohingyaPhonetic'
$config = 'Software\Rohingya Language Institute\RLI Rohingya Phonetic'
$programs = 'RLIRohingyaPhonetic-x86_64.dll', 'RLIRohingyaPhonetic-i686.dll', 'RLIRohingyaPhoneticSettings.exe', 'RLIRohingyaPhoneticAddLanguage.exe', 'Uninstall.exe'
$versioned = $programs | Where-Object { $_ -ne 'Uninstall.exe' }
$font = Join-Path $env:windir 'Fonts\RLISans-Regular.ttf'

Check (@(Entries).Count -eq 0) 'the machine starts without the keyboard'
Check (-not (Test-Path $font)) 'the machine starts without the font'
# A different copy of the font under the same name, as a person could have installed it from elsewhere: it has to be
# back, byte for byte and still in Windows' list of fonts, once the keyboard is removed.
$foreignHash = $null; $firstFont = $null
if ($ForeignFont) {
  Copy-Item (Resolve-Path $ForeignFont).Path $font
  Set-ItemProperty 'HKLM:\Software\Microsoft\Windows NT\CurrentVersion\Fonts' -Name 'RLI Sans (TrueType)' -Value 'RLISans-Regular.ttf'
  $foreignHash = (Get-FileHash $font -Algorithm SHA256).Hash
  Write-Host "A copy of the font from elsewhere is in place before the install: $foreignHash"
}
$othersAtStart = OthersRecords
$listAtStart = OthersInList
$wholeListAtStart = @(LanguageList | ForEach-Object { "$($_.LanguageTag)|$($_.Tips)" })
Write-Host "Records of other keyboards at the start: $($othersAtStart.Count) lines; language list: $($wholeListAtStart -join ' ; ')"

if ($Before) {
  $Before = (Resolve-Path $Before).Path
  Check ((RunAndWait $Before @('/S') 240) -eq 0) 'the earlier version installed without an error'
  $old = @(Entries)
  Write-Host "Before the upgrade: $($old.Count) entry: $($old.DisplayName) $($old.DisplayVersion)"
  ListPictures 'before-upgrade'
}

$sig = Get-AuthenticodeSignature -FilePath $Setup
Write-Host "Setup signature: $($sig.Status), $($sig.SignerCertificate.Subject)"
if ($Unsigned) { NotTested 'Setup has a valid signature of Shofi Alom (this candidate is not signed yet)' }
else {
  Check ($sig.Status -eq 'Valid') 'Setup has a valid signature'
  Check ($sig.SignerCertificate.Subject -like '*Shofi Alom*') 'Setup is signed by Shofi Alom'
}
Check ((RunAndWait $Setup @('/S') 240) -eq 0) 'silent install finished without an error'

foreach ($f in $programs) {
  $path = Join-Path $dir $f
  $there = Test-Path $path
  Check $there "$f is installed"
  if (-not $there) { continue }
  if ($Unsigned) { NotTested "$f has a valid signature (this candidate is not signed yet)" }
  else { Check ((Get-AuthenticodeSignature -FilePath $path).Status -eq 'Valid') "$f has a valid signature" }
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
# Windows on Arm: x64 and ARM64 programs read the same registration, so it has to name the forwarder, and the ARM64
# keyboard file has to be there for Windows to lead ARM64 programs to.
$arm = $env:PROCESSOR_ARCHITECTURE -eq 'ARM64' -or $env:PROCESSOR_ARCHITEW6432 -eq 'ARM64'
if ($arm) {
  $server = (Get-ItemProperty "HKLM:\Software\Classes\CLSID\$clsid\InprocServer32" -ErrorAction SilentlyContinue).'(default)'
  Write-Host "Windows on Arm: programs load the keyboard from $server"
  Check ("$server" -like '*RLIRohingyaPhonetic-arm64x.dll') 'on Arm the registration names the forwarder file'
  Check (Test-Path (Join-Path $dir 'RLIRohingyaPhonetic-aarch64.dll')) 'on Arm the ARM64 keyboard file is installed'
  Check (Test-Path (Join-Path $dir 'RLIRohingyaPhonetic-arm64x.dll')) 'on Arm the forwarder file is installed'
} else {
  Check (-not (Test-Path (Join-Path $dir 'RLIRohingyaPhonetic-aarch64.dll'))) 'the Arm files are not put on a computer that is not Arm'
}
Check (Test-Path $font) 'the font is installed'
$ownFont = Join-Path $dir 'fonts\RLISans-Regular.ttf'
if (Test-Path $ownFont) {
  Check ((Get-FileHash $font -Algorithm SHA256).Hash -eq (Get-FileHash $ownFont -Algorithm SHA256).Hash) 'while the keyboard is installed, Windows holds the keyboard''s own version of the font'
}
$menu = Join-Path $env:ProgramData 'Microsoft\Windows\Start Menu\Programs'
$shortcuts = @(Get-ChildItem $menu -Recurse -Filter '*Rohingya*.lnk' -ErrorAction SilentlyContinue)
Write-Host "Start menu: $($shortcuts.Name -join ', ')"
Check ($shortcuts.Count -eq 1 -and $shortcuts[0].BaseName -eq 'Rohingya Phonetic Keyboard Settings') 'the Start menu has one shortcut, under the product name'

# The name Windows shows on the second line of the entry is the description of the keyboard's profile.
foreach ($view in 'HKLM:\SOFTWARE\Microsoft\CTF\TIP', 'HKLM:\SOFTWARE\WOW6432Node\Microsoft\CTF\TIP') {
  $names = @(Get-ChildItem "$view\$clsid\LanguageProfile" -ErrorAction SilentlyContinue | ForEach-Object {
    $number = $_.PSChildName
    Get-ChildItem $_.PSPath | ForEach-Object { "$number=$((Get-ItemProperty $_.PSPath).Description)" } })
  Write-Host "Profile names in ${view}: $($names -join ' ; ')"
  $wrong = @($names | Where-Object { $_ -notmatch '=Rohingya Phonetic$' })
  Check ($names.Count -ge 1 -and $wrong.Count -eq 0) "every profile of the keyboard is named 'Rohingya Phonetic' ($($names.Count) profiles, $($wrong.Count) with another name)"
  $owners = @(Get-ChildItem "$view\$clsid\LanguageProfile" -ErrorAction SilentlyContinue | ForEach-Object { Get-ChildItem $_.PSPath } | ForEach-Object { $_.PSChildName } | Sort-Object -Unique)
  Check ($owners.Count -eq 1 -and $owners[0] -eq $profileId) "the keyboard registers its own profile and no other ($($owners -join ', '))"
}

$list = @(LanguageList)
$list | ForEach-Object { Write-Host "Language list: $($_.LanguageTag)  $($_.Tips)" }
$mine = @($list | Where-Object { $_.Tips -match 'B9D4760F' })
Check ($mine.Count -eq 1) 'the keyboard is in the language list once'
Check ($mine.Count -eq 1 -and $mine[0].LanguageTag -like 'rhg*') "the keyboard stands under the Rohingya language ($($mine.LanguageTag))"
Check ($mine.Count -eq 1 -and @(($mine[0].Tips -split ' ') | Where-Object { $_ }).Count -eq 1) "the Rohingya entry holds this keyboard and nothing else ($($mine.Tips))"
Check ($list[0].LanguageTag -like 'en*') 'English stays the first language'
$tag = if ($mine.Count -eq 1) { $mine[0].LanguageTag } else { 'rhg-Zzzz' }
$shown = powershell.exe -NoProfile -Command "[Windows.Globalization.Language,Windows.Globalization,ContentType=WindowsRuntime] | Out-Null; ([Windows.Globalization.Language]::new('$tag')).DisplayName"
Check ($shown -eq 'Rohingya') "Windows names the language '$shown' in a new program (wanted: Rohingya)"
$cached = (Get-ItemProperty "HKCU:\Control Panel\International\User Profile\$tag" -ErrorAction SilentlyContinue).CachedLanguageName
Check ($cached -eq 'Rohingya') "the name Settings shows for the language is '$cached' (wanted: Rohingya)"

# For the record: every name Windows' own tables give for the tag, read in a new program.
$names = @'
Add-Type -Namespace Candidate -Name Locale -MemberDefinition '[DllImport("kernel32.dll", CharSet = CharSet.Unicode)] public static extern int GetLocaleInfoEx(string name, uint type, System.Text.StringBuilder data, int size);'
foreach ($f in @(@('localized display name', 0x2), @('English display name', 0x72), @('native display name', 0x73), @('localized language name', 0x6f), @('English language name', 0x1001), @('native language name', 0x4), @('parent', 0x6d))) {
  $b = New-Object Text.StringBuilder 256
  [void][Candidate.Locale]::GetLocaleInfoEx('TAG', [uint32]$f[1], $b, 256)
  '  name of the language, ' + $f[0] + ': [' + $b.ToString() + ']'
}
'@.Replace('TAG', $tag)
powershell.exe -NoProfile -EncodedCommand ([Convert]::ToBase64String([Text.Encoding]::Unicode.GetBytes($names))) | ForEach-Object { Write-Host $_ }

$changed = Changed $othersAtStart (OthersRecords)
$changed | Select-Object -First 40 | ForEach-Object { Write-Host "  other keyboards' records: $_" }
Check ($changed.Count -eq 0) "no record of another keyboard was added, changed or removed by the install ($($changed.Count) lines differ)"
$changedList = Changed $listAtStart (OthersInList)
Check ($changedList.Count -eq 0) "the other languages keep their keyboards in the language list ($($changedList -join ' ; '))"

$log = Join-Path $env:ProgramData 'RLI Rohingya Phonetic\setup.log'
if (Test-Path $log) { Write-Host '---- setup.log'; Get-Content $log | Write-Host; Write-Host '----' }
Write-Host '---- the keyboard''s own settings for the whole machine'
& reg.exe query "HKLM\$config" 2>$null | Where-Object { $_.Trim() } | ForEach-Object { Write-Host "  $_" }
Write-Host '----'

if ($Twice) {
  # Setup run a second time over itself, as a repair or a later update would: whose font is in the Fonts folder was
  # written down at the first run and must not change, or removal would take away a font that is the person's.
  $ownerBefore = (Get-ItemProperty "HKLM:\$config" -ErrorAction SilentlyContinue).FontOwner
  Check ((RunAndWait $Setup @('/S') 240) -eq 0) 'a second run of Setup over itself finished without an error'
  $ownerAfter = (Get-ItemProperty "HKLM:\$config" -ErrorAction SilentlyContinue).FontOwner
  Check ("$ownerBefore" -ne '' -and $ownerBefore -eq $ownerAfter) "whose font it is was not changed by the second run (before $ownerBefore, after $ownerAfter)"
}

if ($MarkOnly) {
  # As after releases 2.0.9 to 2.0.18: only the mark says the font is the keyboard's; nothing else was written down
  # and the keyboard's folder holds no copy of the font. An update from there must still know the font as its own.
  $key = "HKLM:\$config"
  foreach ($name in 'FontOwner', 'FontHash', 'FontHashNext', 'FontFolder', 'FontNameKept', 'FontNameBefore', 'FontRules', 'FontBySetup') { Remove-ItemProperty $key -Name $name -ErrorAction SilentlyContinue }
  Set-ItemProperty $key -Name 'RLISans-Regular.ttf' -Value 1 -Type DWord
  Remove-Item (Join-Path $dir 'fonts\RLISans-Regular.ttf') -Force -ErrorAction SilentlyContinue
  Check (-not (Test-Path (Join-Path $dir 'fonts\RLISans-Regular.ttf'))) 'the state of an older release is set up: a mark only, no second copy of the font'
  Check ((RunAndWait $Setup @('/S') 240) -eq 0) 'the update over that state finished without an error'
  $owner = (Get-ItemProperty $key -ErrorAction SilentlyContinue).FontOwner
  Check ($owner -eq 1) "the font the older release installed is known as the keyboard's own after the update (written down: $owner)"
  Check (-not (Test-Path (Join-Path $dir 'fonts\kept-RLISans-Regular.ttf'))) "the keyboard's own older font was not kept as if it were the person's"
}
if ($ReplaceAfter) {
  # The person puts their own font under the name after the keyboard is installed. It is theirs: removal must leave it.
  $aside = "$font.test-aside"
  $firstFont = $foreignHash                     # the font that was there before the keyboard, if one was
  try {
    Rename-Item $font $aside
    Copy-Item (Resolve-Path $ReplaceAfter).Path $font
    $foreignHash = (Get-FileHash $font -Algorithm SHA256).Hash
    Write-Host "The person's own font is put in place after the install: $foreignHash"
  } catch { $firstFont = $null; NotTested "a font put in place after the install: the file could not be replaced on this machine ($_)" }
}

ListPictures 'installed'

if ($TypingTest) {
  # Five separate starts of the test program: a keyboard that works once and not the next time shows here.
  $right = 0; $notMade = 0; $starts = 5
  foreach ($start in 1..$starts) {
    Write-Host "  ---- typing test, start $start of $starts"
    & (Resolve-Path $TypingTest).Path | ForEach-Object { Write-Host "  $_" }
    if ($LASTEXITCODE -eq 0) { $right++ } elseif ($LASTEXITCODE -eq 3) { $notMade++ }
  }
  # A start that could not be made (a window of Windows stayed in front of the test box) says nothing about the
  # keyboard and is counted apart; every start that was made has to be exact.
  $made = $starts - $notMade
  if ($made -gt 0) { Check ($right -eq $made) "real key presses give the Rohingya text of the design ($right of $made starts exact)" }
  if ($notMade -gt 0) { NotTested "real key presses: $notMade of $starts starts could not be made, another window stayed in front of the test box" }
  # A formatted RichEdit box that already holds English: the box itself has to give the typed Rohingya letters RLI Sans
  # and leave the English before and after them in its own font.
  $right = 0; $notMade = 0; $starts = 3
  foreach ($start in 1..$starts) {
    Write-Host "  ---- RichEdit box font test, start $start of $starts"
    & (Resolve-Path $TypingTest).Path --rich | ForEach-Object { Write-Host "  $_" }
    if ($LASTEXITCODE -eq 0) { $right++ } elseif ($LASTEXITCODE -eq 3) { $notMade++ }
  }
  $made = $starts - $notMade
  if ($made -gt 0) { Check ($right -eq $made) "a formatted RichEdit box draws typed Rohingya letters with RLI Sans and English with its own font ($right of $made starts)" }
  if ($notMade -gt 0) { NotTested "RichEdit box font: $notMade of $starts starts could not be made" }
} else { NotTested 'real key presses give the Rohingya text of the design (no typing test given)' }
if ($arm) {
  if ($ArmTypingTest) {
    # The same test built as an ARM64 program: it loads the ARM64 keyboard file through the forwarder.
    $right = 0; $notMade = 0; $starts = 5
    foreach ($start in 1..$starts) {
      Write-Host "  ---- typing test as an ARM64 program, start $start of $starts"
      & (Resolve-Path $ArmTypingTest).Path | ForEach-Object { Write-Host "  $_" }
      if ($LASTEXITCODE -eq 0) { $right++ } elseif ($LASTEXITCODE -eq 3) { $notMade++ }
    }
    $made = $starts - $notMade
    if ($made -gt 0) { Check ($right -eq $made) "real key presses in an ARM64 program give the Rohingya text of the design ($right of $made starts exact)" }
    if ($notMade -gt 0) { NotTested "real key presses in an ARM64 program: $notMade of $starts starts could not be made, another window stayed in front of the test box" }
  } else { NotTested 'real key presses in an ARM64 program (no ARM64 typing test given)' }
}

if ($FontTest) {
  # DirectWrite: what Windows draws by itself, with a fallback the program sets for its own text, and with RLI Sans named.
  # The three cases are reported apart: automatic is what an unchanged program shows; the other two are controls.
  $rows = @(& (Resolve-Path $FontTest).Path)
  $drawn = $LASTEXITCODE
  $rows | ForEach-Object { Write-Host "  $_" }
  $result = @($rows | Where-Object { $_ -like 'DWRITE RESULT*' }) | Select-Object -Last 1
  $complete = @($rows | Where-Object { $_ -like 'DWRITE COMPLETE | yes*' }).Count -eq 1
  Check $complete 'the DirectWrite test made every observation it is built to make'
  if ($result -match 'automatic same as explicit (\d+) of (\d+) \| custom fallback same as explicit (\d+) of (\d+) \| English keeps its font (\d+) of (\d+) \| other scripts unchanged (\d+) of (\d+)') {
    Check ($Matches[1] -eq $Matches[2] -and [int]$Matches[2] -gt 0) "DirectWrite by itself, in an unchanged program: Rohingya drawn from RLI Sans with the glyphs and places of the named font ($($Matches[1]) of $($Matches[2]))"
    Check ($Matches[3] -eq $Matches[4] -and [int]$Matches[4] -gt 0) "DirectWrite with a fallback the program sets for its own text: same glyphs and places as the named font ($($Matches[3]) of $($Matches[4]))"
    Check ($Matches[5] -eq $Matches[6] -and [int]$Matches[6] -gt 0) "English beside Rohingya keeps its own font under that fallback ($($Matches[5]) of $($Matches[6]))"
    Check ($Matches[7] -eq $Matches[8] -and [int]$Matches[8] -gt 0) "Arabic, Persian, Urdu and English are drawn unchanged under that fallback ($($Matches[7]) of $($Matches[8]))"
  } else { Check $false "the DirectWrite test gave its result line (test program ended with $drawn)" }
}

if (Test-Path (Join-Path $dir 'Uninstall.exe')) {
  # The helper's sign-in run can still be waiting for its turn when the keyboard is removed seconds after Setup. A copy
  # of the helper, started after the removal, stands for that late run: it must not put the keyboard back.
  $late = Join-Path ([IO.Path]::GetTempPath()) 'late-sign-in-run.exe'
  Copy-Item (Join-Path $dir 'RLIRohingyaPhoneticAddLanguage.exe') $late -Force
  # The uninstaller copies itself to a temporary folder and returns at once, so wait for its last step.
  $held = $null
  if ($HoldFont) {
    # A program that holds the font file so that it can be read but neither deleted nor renamed, during the removal.
    $held = [IO.File]::Open($font, 'Open', 'Read', 'Read')
  }
  [void](RunAndWait (Join-Path $dir 'Uninstall.exe') @('/S') 120)
  if ($held) {
    for ($i = 0; $i -lt 120 -and (Test-Path $uninstallKey); $i++) { Start-Sleep -Seconds 1 }
    Start-Sleep -Seconds 5
    $keptCopy = Join-Path $dir 'fonts\kept-RLISans-Regular.ttf'
    $keptNow = if (Test-Path $keptCopy) { (Get-FileHash $keptCopy -Algorithm SHA256).Hash } else { 'no file' }
    Check (-not (Test-Path $uninstallKey)) 'the removal with the font held by a program ran to its end'
    Check ($keptNow -eq $foreignHash) "with the font held by a program during removal, the person's font is still kept, byte for byte (kept copy: $($keptNow.Substring(0, [Math]::Min(12, $keptNow.Length))), theirs: $($foreignHash.Substring(0, 12)))"
    Check ($null -ne (Get-ItemProperty "HKLM:\$config" -ErrorAction SilentlyContinue).FontOwner) 'what is written down about the font stays while the removal is unfinished'
    Check ((Test-Path $log) -and [bool](Select-String -Path $log -SimpleMatch 'could not be put back now' -Quiet)) 'the removal itself reported that the font could not be put back while it was held'
    $held.Close()
    # The program lets go. The keyboard is installed and removed once more: now the person's font has to come back.
    Check ((RunAndWait $Setup @('/S') 240) -eq 0) 'Setup ran again after the unfinished removal'
    [void](RunAndWait (Join-Path $dir 'Uninstall.exe') @('/S') 120)
  }
  for ($i = 0; $i -lt 120 -and (Test-Path $uninstallKey); $i++) { Start-Sleep -Seconds 1 }
  Start-Sleep -Seconds 5
  $lateRun = Start-Process -FilePath $late -PassThru                 # no arguments, as at sign-in
  $null = $lateRun.Handle
  $ended = if ($lateRun.WaitForExit(120000)) { $lateRun.ExitCode } else { $lateRun.Kill(); 'not in two minutes' }
  Check ($ended -eq 0 -and (Test-Path $log) -and [bool](Select-String -Path $log -SimpleMatch 'no longer installed: nothing added' -Quiet)) "a sign-in run that comes after the removal adds nothing (ended with $ended)"
  Remove-Item $late -Force -ErrorAction SilentlyContinue
  Check (@(Entries).Count -eq 0) 'removal took out the Installed apps entry'
  Check (-not (Test-Path "HKLM:\Software\Classes\CLSID\$clsid")) 'removal took out the 64-bit registration'
  Check (-not (Test-Path "HKLM:\Software\Classes\WOW6432Node\CLSID\$clsid")) 'removal took out the 32-bit registration'
  foreach ($view in 'HKLM\SOFTWARE\Microsoft\CTF\TIP', 'HKLM\SOFTWARE\WOW6432Node\Microsoft\CTF\TIP', 'HKCU\Software\Microsoft\CTF\TIP') {
    $left = @(& reg.exe query "$view\$clsid" /s 2>$null | Where-Object { $_.Trim() })
    $left | Select-Object -First 30 | ForEach-Object { Write-Host "  left in the text framework: $_" }
    Check ($left.Count -eq 0) "removal took the keyboard's record out of the text framework ($view, $($left.Count) lines left)"
  }
  Check (-not (Test-Path "HKLM:\Software\Classes\$fontBox") -and -not (Test-Path "HKLM:\Software\Microsoft\Office\Word\Addins\$fontBox")) 'removal took out the Word font box registration'
  if ($firstFont) {
    Check (-not (Test-Path "HKCU:\$config")) 'removal took out this person''s settings of the keyboard (what is written down about the kept font stays by design)'
  } else { Check (-not (Test-Path "HKLM:\$config") -and -not (Test-Path "HKCU:\$config")) 'removal took out the keyboard''s own settings' }
  # Windows keeps an installed font open, so its file goes at the next restart; its registration goes at once.
  $fontNames = Get-ItemProperty 'HKLM:\Software\Microsoft\Windows NT\CurrentVersion\Fonts'
  $waiting = @((Get-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager' -ErrorAction SilentlyContinue).PendingFileRenameOperations) -match 'Fonts\\RLISans-Regular\.ttf$'
  if ($foreignHash) {
    $now = if (Test-Path $font) { (Get-FileHash $font -Algorithm SHA256).Hash } else { 'no file' }
    Check ($now -eq $foreignHash) "the font copy from elsewhere is back byte for byte after removal (before $($foreignHash.Substring(0, 12)), after $($now.Substring(0, [Math]::Min(12, $now.Length))))"
    Check ($fontNames.'RLI Sans (TrueType)' -eq 'RLISans-Regular.ttf') 'the font copy from elsewhere is still in Windows'' list of fonts after removal'
    Check ($waiting.Count -eq 0) "the font copy from elsewhere is not marked to go at the next restart (marked: $($waiting.Count))"
    $keptCopy = Join-Path $dir 'fonts\kept-RLISans-Regular.ttf'
    if ($firstFont) {
      # Two fonts of the person's: the one from before the keyboard and the one installed since. Neither may be lost.
      $keptNow = if (Test-Path $keptCopy) { (Get-FileHash $keptCopy -Algorithm SHA256).Hash } else { 'no file' }
      Check ($keptNow -eq $firstFont) "the person's earlier font is still kept, byte for byte (kept copy: $($keptNow.Substring(0, [Math]::Min(12, $keptNow.Length))), theirs: $($firstFont.Substring(0, 12)))"
    } else { Check (-not (Test-Path $keptCopy)) 'removal left no kept copy behind in the keyboard''s folder' }
  } else {
    Check ($null -eq $fontNames.'RLI Sans (TrueType)') 'removal took the font that Setup had added out of the list of fonts'
    # A font a program still holds is renamed aside and only that renamed copy waits for the restart; the name is free.
    Check (-not (Test-Path $font)) "the font file is gone from its name (file there: $(Test-Path $font))"
    Check ($waiting.Count -eq 0) "the font's own name is not marked for removal at the next restart, so a new install before a restart keeps its font (marked: $($waiting.Count))"
  }
  Check (@(Get-ChildItem $menu -Recurse -Filter '*Rohingya*.lnk' -ErrorAction SilentlyContinue).Count -eq 0) 'removal took out the Start menu shortcut'
  $run = (Get-ItemProperty 'HKLM:\Software\Microsoft\Windows\CurrentVersion\Run' -ErrorAction SilentlyContinue).'RLI Rohingya Phonetic'
  Check ($null -eq $run) 'removal left nothing that starts at sign-in'
  $after = @(LanguageList | ForEach-Object { "$($_.LanguageTag)|$($_.Tips)" })
  Check ((Changed $wholeListAtStart $after).Count -eq 0) "the language list is as it was before the install ($($after -join ' ; '))"
  Check (-not (Test-Path (Join-Path $env:windir 'Globalization\rhg-Zzzz.nlp'))) 'removal took out the definition of the language name'
  $changed = Changed $othersAtStart (OthersRecords)
  $changed | Select-Object -First 40 | ForEach-Object { Write-Host "  other keyboards' records: $_" }
  Check ($changed.Count -eq 0) "no record of another keyboard was added, changed or removed by the removal ($($changed.Count) lines differ)"
  if (Test-Path $log) { Write-Host '---- setup.log after the removal (last 40 lines)'; Get-Content $log -Tail 40 | Write-Host; Write-Host '----' }
  if (Test-Path $dir) { Write-Host 'Left until the next restart:'; Get-ChildItem $dir | ForEach-Object { Write-Host "  $($_.Name)" } }
} else { Check $false 'the uninstaller is there to run' }

Write-Host "RESULT  passed $passed, failed $failed, not tested $untested"
if ($failed) { exit 1 }
