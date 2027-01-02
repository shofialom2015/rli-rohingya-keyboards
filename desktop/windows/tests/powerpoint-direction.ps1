# How PowerPoint orders two Rohingya words, without the keyboard: the same text is put into a text box and then treated
# in several ways PowerPoint itself offers. For each way the places of the letters, what the file stores, and a
# picture of the slide are printed. PowerPoint comes from Microsoft's own deployment tool, unactivated.
param([string]$Font)
$ErrorActionPreference = 'Stop'
function Say([string]$s) { Write-Host $s }
$work = Join-Path $env:TEMP 'pp-direction'; New-Item -ItemType Directory -Force $work | Out-Null
Set-Content (Join-Path $work 'pp.xml') @'
<Configuration>
  <Add OfficeClientEdition="64" Channel="PerpetualVL2024">
    <Product ID="ProPlus2024Volume">
      <Language ID="en-us" />
      <ExcludeApp ID="Access" /><ExcludeApp ID="Groove" /><ExcludeApp ID="Lync" /><ExcludeApp ID="OneDrive" />
      <ExcludeApp ID="OneNote" /><ExcludeApp ID="Outlook" /><ExcludeApp ID="Publisher" /><ExcludeApp ID="Teams" /><ExcludeApp ID="Bing" /><ExcludeApp ID="Word" />
    </Product>
  </Add>
  <Display Level="None" AcceptEULA="TRUE" />
  <Updates Enabled="FALSE" />
</Configuration>
'@
Copy-Item $Font (Join-Path $env:WINDIR 'Fonts\RLISans-Regular.ttf')
New-ItemProperty 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Fonts' -Name 'RLI Sans (TrueType)' -Value 'RLISans-Regular.ttf' -Force | Out-Null
Add-Type -TypeDefinition 'using System.Runtime.InteropServices; public static class G { [DllImport("gdi32.dll", CharSet = CharSet.Unicode)] public static extern int AddFontResourceW(string f); }'
Say "fonts added: $([G]::AddFontResourceW((Join-Path $env:WINDIR 'Fonts\RLISans-Regular.ttf')))"
Invoke-WebRequest 'https://officecdn.microsoft.com/pr/wsus/setup.exe' -OutFile (Join-Path $work 'setup.exe') -UseBasicParsing
$sig = Get-AuthenticodeSignature (Join-Path $work 'setup.exe')
if ($sig.Status -ne 'Valid' -or $sig.SignerCertificate.Subject -notmatch 'O=Microsoft Corporation') { throw 'the deployment tool is not signed by Microsoft' }
$p = Start-Process (Join-Path $work 'setup.exe') -ArgumentList '/configure', (Join-Path $work 'pp.xml') -PassThru -Wait
Say "PowerPoint installed: exit $($p.ExitCode)"
New-Item 'HKCU:\Software\Microsoft\Office\16.0\Common\General' -Force | Out-Null
Set-ItemProperty 'HKCU:\Software\Microsoft\Office\16.0\Common\General' ShownFirstRunOptin 1 -Type DWord
Add-Type -AssemblyName System.IO.Compression.FileSystem

function Text($cps) { -join ($cps -split ' ' | ForEach-Object { [char]::ConvertFromUtf32([Convert]::ToInt32($_, 16)) }) }
$kit = '10D11 10D1E 10D03 10D1D 10D01 10D22'; $sal = '10D0F 10D1D 10D13 10D1D 10D14'
# The window helper is the one of word-trials.ps1. At its first start PowerPoint may show a dialog of its own and answers
# no question until it is closed.
$whole = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'word-trials.ps1')) -replace "`r`n", "`n"
$from = $whole.IndexOf('Add-Type', $whole.IndexOf('function Say(')); $keys = $whole.IndexOf('public static class Keys6'); $from = $whole.LastIndexOf('Add-Type', $keys)
. ([scriptblock]::Create($whole.Substring($from, $whole.IndexOf("`n'@", $keys) + 3 - $from)))
function StartPowerPoint {
  $pres = $null
  foreach ($try in 1..10) {
    $script:pp = New-Object -ComObject PowerPoint.Application; try { $script:pp.Visible = -1 } catch { Say "not shown yet ($try): $($_.Exception.Message)" }
    Start-Sleep -Seconds 8
    foreach ($one in Get-Process POWERPNT -ErrorAction SilentlyContinue) { Say "PowerPoint's windows ($try): $([Keys6]::WindowsOf([uint32]$one.Id))"; $closed = [Keys6]::CloseDialogs([uint32]$one.Id); if ($closed) { Say "dialog closed: $closed"; Start-Sleep -Seconds 3 } }
    try { $pres = $script:pp.Presentations.Add() } catch { Say "PowerPoint not ready ($try): $($_.Exception.Message)" }
    if ($pres) { break }
  }
  $pres
}
$pres = StartPowerPoint
if (-not $pres) { throw 'PowerPoint gave no presentation' }
Say "PowerPoint $($pp.Version) build $($pp.Build)"
$script:count = 0
function Stored($file, $number) {
  $z = [IO.Compression.ZipFile]::Open($file, 'Read'); $r = New-Object IO.StreamReader($z.GetEntry("ppt/slides/slide$number.xml").Open()); $x = $r.ReadToEnd(); $r.Dispose(); $z.Dispose()
  (@([regex]::Matches($x, '<a:pPr[^>]*>|<a:rPr[^>]*>|<a:rtl[^>]*>') | ForEach-Object Value) -join ' ')
}
function ReadSlide($slide, $way, $name) {
  $t = $slide.Shapes.Item(1).TextFrame.TextRange; $o = @(); $text = [string]$t.Text; $i = 0
  while ($i -lt $text.Length) {
    $two = [char]::IsHighSurrogate($text[$i]); $n = if ($two) { 2 } else { 1 }
    $c = $t.Characters($i + 1, $n); $o += ('{0:X4}@{1:N0}' -f [char]::ConvertToUtf32($text, $i), $c.BoundLeft); $i += $n
  }
  # first word against second word: the middle of each
  Say "PP $way | $name | paragraph direction $($t.ParagraphFormat.TextDirection) | $($o -join ' ')"
  $png = Join-Path $work "$($script:count).png"; $slide.Export($png, 'PNG', 640, 360)
  Say "PICTURE pp $way $name begins"; Say ([Convert]::ToBase64String([IO.File]::ReadAllBytes($png))); Say "PICTURE pp $way $name ends"
}
# Which way do the letters inside ONE word run? (Found 2 Jan 2027: the places of the letters of a Rohingya word rise from
# left to right, so the word itself stands backwards although its letters are joined.) Other right-to-left scripts are
# measured beside it, and every setting PowerPoint offers. Ways marked "compare" are only for understanding.
function Order($slide) {
  $t = $slide.Shapes.Item(1).TextFrame.TextRange; $text = [string]$t.Text; $x = @(); $i = 0
  while ($i -lt $text.Length) { $n = if ([char]::IsHighSurrogate($text[$i])) { 2 } else { 1 }; $cp = [char]::ConvertToUtf32($text, $i)
    if (($cp -ge 0x10D00 -and $cp -lt 0x10D40) -or ($cp -ge 0x1E900 -and $cp -lt 0x1E960) -or ($cp -ge 0x590 -and $cp -lt 0x900)) { $x += $t.Characters($i + 1, $n).BoundLeft }; $i += $n }
  $x = @($x | Select-Object -First 4)
  $up = $true; $down = $true; for ($k = 1; $k -lt $x.Count; $k++) { if ($x[$k] -ge $x[$k - 1]) { $down = $false }; if ($x[$k] -le $x[$k - 1]) { $up = $false } }
  if ($down) { 'RIGHT TO LEFT' } elseif ($up) { 'BACKWARDS, left to right' } else { 'mixed' }
}
$toRight = { param($t) $t.ParagraphFormat.TextDirection = 2; $x = [string]$t.Text; $i = 0
  while ($i -lt $x.Length) { $n = if ([char]::IsHighSurrogate($x[$i])) { 2 } else { 1 }; $t.Characters($i + 1, $n).LanguageID = $(if ($x[$i] -match '[a-z]') { 1033 } else { 0x2000 }); $i += $n } }
$rows = @(@('Arabic', '643 62A 627 628', { }), @('one word', $kit, $toRight), @('two words', "$kit 20 $sal", $toRight), @('English, then two words', "61 62 20 $kit 20 $sal", $toRight), @('two words, then English', "$kit 20 $sal 20 61 62", $toRight))
foreach ($row in $rows) {
  try {
    $script:count++; $s = $pres.Slides.Add($pres.Slides.Count + 1, 12); $b = $s.Shapes.AddTextbox(1, 30, 120, 880, 160)
    $t = $b.TextFrame.TextRange; $t.Text = Text $row[1]; $t.Font.Size = 60
    if ($row[1] -match '10D') { foreach ($f in 'Name', 'NameAscii', 'NameOther', 'NameComplexScript') { try { $t.Font.$f = 'RLI Sans' } catch { } } }
    & $row[2] $t
    Say "ORDER $($row[0]) | slide $($s.SlideIndex) | $(Order $s)"; ReadSlide $s $row[0] 'word'
  } catch { Say "ORDER $($row[0]) | NOT MADE: $($_.Exception.Message)" }
}
# PowerPoint takes the direction of a word from the LANGUAGE the text is marked with, when Windows knows that language as a
# right-to-left one (measured 2 Jan 2027: Arabic, Hebrew and ff-Adlm turn a Rohingya word right, rhg and rhg-Rohg do not,
# because Windows does not know them). So Rohingya itself is made known to Windows, with Windows' own builder, and the same
# file is opened again, marked as Rohingya.
$file = Join-Path $work 'a.pptx'; $pres.SaveCopyAs($file)
function TryTags($when, $tags) {
  foreach ($tag in $tags) {
    try {
      $script:count++; $f2 = Join-Path $work "b$($script:count).pptx"; Copy-Item $file $f2
      $z = [IO.Compression.ZipFile]::Open($f2, 'Update')
      foreach ($n in 2..5) { $name = "ppt/slides/slide$n.xml"
        $e = $z.GetEntry($name); $r = New-Object IO.StreamReader($e.Open()); $x = $r.ReadToEnd(); $r.Dispose(); $e.Delete()
        $x = $x.Replace('lang="LID8192"', "lang=`"$tag`"")
        $w = New-Object IO.StreamWriter($z.CreateEntry($name).Open(), (New-Object Text.UTF8Encoding $false)); $w.Write($x); $w.Dispose() }
      $z.Dispose()
      $two = $script:pp.Presentations.Open($f2, 0, 0, -1)
      foreach ($n in 2..5) { Say "ORDER $when | language $tag | $($rows[$n - 1][0]) | $(Order $two.Slides.Item($n)) | $(Stored $f2 $n)"; ReadSlide $two.Slides.Item($n) "$when, $tag" $rows[$n - 1][0] }
      $two.Saved = -1; $two.Close()
    } catch { Say "ORDER $when | language $tag | NOT MADE: $($_.Exception.Message)" }
  }
}
Add-Type -AssemblyName sysglobl
function MakeKnown($name, $kind, $specific, $scripts = 'Rohg') {
  try {
    $b = New-Object Globalization.CultureAndRegionInfoBuilder $name, ([Globalization.CultureAndRegionModifiers]$kind)
    $b.LoadDataFromCultureInfo((New-Object Globalization.CultureInfo $name))
    if ($kind -eq 'None') { $b.LoadDataFromRegionInfo([Globalization.RegionInfo]'US'); $b.TwoLetterISORegionName = '001'; $b.ThreeLetterISORegionName = 'ZZZ'; $b.ThreeLetterWindowsRegionName = 'ZZZ'; $b.RegionEnglishName = 'World'; $b.RegionNativeName = 'World' }
    $b.CultureEnglishName = 'Rohingya'; $b.CultureNativeName = 'Rohingya'; $b.IsRightToLeft = $true
    $f = Join-Path $work "$name.ldml"; $b.Save($f); $t = [IO.File]::ReadAllText($f)
    $t = [regex]::Replace($t, '(<msLocale:(?:englishLanguage|nativeLanguage) type=")[^"]*(")', '${1}Rohingya${2}')
    $t = ([regex]'</msLocale:unicodeRanges>').Replace($t, '<msLocale:layoutProgress type="horizontalRightToLeft" /></msLocale:unicodeRanges>', 1)
    if ($specific) { $t = [regex]::Replace($t, '\s*<msLocale:specificCultureName type="[^"]*" />', ''); $t = ([regex]'(<msLocale:cultureAndRegionModifier type="neutral" />)').Replace($t, ('$1<msLocale:specificCultureName type="' + $specific + '" />'), 1) }
    $t = [regex]::Replace($t, '(?s)<msLocale:scripts>.*?</msLocale:scripts>|<msLocale:scripts />', '')
    $t = ([regex]'</msLocale:fontSignature>').Replace($t, ('</msLocale:fontSignature><msLocale:scripts>' + (-join ($scripts -split ';' | ForEach-Object { '<msLocale:script type="' + $_ + '" />' })) + '</msLocale:scripts>'), 1)
    [IO.File]::WriteAllText($f, $t); [Globalization.CultureAndRegionInfoBuilder]::CreateFromLdml($f).Register(); Say "DEFINED $name ($kind), scripts $scripts"
  } catch { $e = $_.Exception; while ($e.InnerException) { $e = $e.InnerException }; Say "DEFINED $name | FAILED: $($e.Message)" }
}
# NKo stays left to right although Windows knows its language as right to left, so Office seems to look at the SCRIPTS a
# language is written in and to know only some of them. The same definition of Rohingya is tried with a script Office knows
# named second. Name, letters and direction stay Rohingya's own.
$names = 'rhg-Zzzz-001', 'rhg-Zzzz'
foreach ($scripts in 'Rohg', 'Rohg;Adlm') {
  if ($pres) { $pres.Saved = -1; try { $script:pp.Quit() } catch { } }; Start-Sleep -Seconds 3; Get-Process POWERPNT -ErrorAction SilentlyContinue | Stop-Process -Force
  MakeKnown 'rhg-Zzzz-001' 'None' '' $scripts; MakeKnown 'rhg-Zzzz' 'Neutral' 'rhg-Zzzz-001' $scripts
  $pres = StartPowerPoint
  TryTags "scripts $scripts" $names
  foreach ($n in $names) { try { [Globalization.CultureAndRegionInfoBuilder]::Unregister($n); Say "TAKEN OUT $n" } catch { Say "TAKEN OUT $n | FAILED: $($_.Exception.Message)" } }
}
if ($pres) { $pres.Saved = -1; try { $script:pp.Quit() } catch { } }; Get-Process POWERPNT -ErrorAction SilentlyContinue | Stop-Process -Force
