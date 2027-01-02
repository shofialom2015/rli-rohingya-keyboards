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
$pres = $null
foreach ($try in 1..10) {
  $pp = New-Object -ComObject PowerPoint.Application; try { $pp.Visible = -1 } catch { Say "not shown yet ($try): $($_.Exception.Message)" }
  Start-Sleep -Seconds 8
  foreach ($one in Get-Process POWERPNT -ErrorAction SilentlyContinue) { Say "PowerPoint's windows ($try): $([Keys6]::WindowsOf([uint32]$one.Id))"; $closed = [Keys6]::CloseDialogs([uint32]$one.Id); if ($closed) { Say "dialog closed: $closed"; Start-Sleep -Seconds 3 } }
  try { $pres = $pp.Presentations.Add() } catch { Say "PowerPoint not ready ($try): $($_.Exception.Message)" }
  if ($pres) { break }
}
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
$rows = @(
  @('Rohingya', $kit, { }), @('Arabic', '643 62A 627 628', { }), @('Hebrew', '5E9 5DC 5D5 5DD', { }), @('NKo', '7D2 7DE 7CF 7D3', { }),
  @('Adlam', '1E922 1E923 1E924 1E925', { }), @('Syriac', '710 712 713 715', { }),
  @('Rohingya, paragraph right to left', $kit, { param($t) $t.ParagraphFormat.TextDirection = 2 }),
  @('Arabic, paragraph right to left', '643 62A 627 628', { param($t) $t.ParagraphFormat.TextDirection = 2 }),
  @('Rohingya, only the complex-script font named', $kit, { param($t) $t.Font.Name = 'Aptos'; $t.Font.NameComplexScript = 'RLI Sans' }),
  @('Rohingya, language number 0x2000', $kit, { param($t) $t.LanguageID = 0x2000 }),
  @('Rohingya, language number 0x0C00', $kit, { param($t) $t.LanguageID = 0x0C00 }),
  @('compare: Rohingya marked as Arabic', $kit, { param($t) $t.LanguageID = 1025 }),
  @('compare: Arabic word before', "643 62A 627 628 20 $kit", { }),
  @('compare: mark 200F before the word', "200F $kit", { }), @('compare: 202B around the word', "202B $kit 202C", { }),
  @('compare: 2067 around the word', "2067 $kit 2069", { }), @('compare: 202E around the word', "202E $kit 202C", { }),
  @('compare: 202E around two words', "202E $kit 20 $sal 202C", { }))
foreach ($row in $rows) {
  try {
    $script:count++; $s = $pres.Slides.Add($pres.Slides.Count + 1, 12); $b = $s.Shapes.AddTextbox(1, 30, 120, 880, 160)
    $t = $b.TextFrame.TextRange; $t.Text = Text $row[1]; $t.Font.Size = 60
    if ($row[1] -match '10D') { foreach ($f in 'Name', 'NameAscii', 'NameOther', 'NameComplexScript') { try { $t.Font.$f = 'RLI Sans' } catch { } } }
    & $row[2] $t
    Say "ORDER $($row[0]) | slide $($s.SlideIndex) | $(Order $s)"; ReadSlide $s $row[0] 'word'
  } catch { Say "ORDER $($row[0]) | NOT MADE: $($_.Exception.Message)" }
}
# what only the file can say: the language tag of the text, and "right to left run"
$file = Join-Path $work 'a.pptx'; $pres.SaveCopyAs($file)
foreach ($n in 1..$pres.Slides.Count) { Say "STORED slide $n | $(Stored $file $n)" }
$k = 0
foreach ($way in @(@('rhg-Rohg', ''), @('rhg-Rohg', '<a:rtl/>'), @('rhg', '<a:rtl/>'), @('ff-Adlm', '<a:rtl/>'), @('ar-SA', ''), @('ar-SA', '<a:rtl/>'), @('he-IL', '<a:rtl/>'))) {
  try {
    $k++; $f2 = Join-Path $work "b$k.pptx"; Copy-Item $file $f2
    $z = [IO.Compression.ZipFile]::Open($f2, 'Update'); $name = 'ppt/slides/slide7.xml'
    $e = $z.GetEntry($name); $r = New-Object IO.StreamReader($e.Open()); $x = $r.ReadToEnd(); $r.Dispose(); $e.Delete()
    $x = [regex]::Replace($x, '(<a:rPr[^>]*) lang="[^"]*"', "`$1 lang=`"$($way[0])`""); $x = $x.Replace('</a:rPr>', "$($way[1])</a:rPr>")
    $w = New-Object IO.StreamWriter($z.CreateEntry($name).Open(), (New-Object Text.UTF8Encoding $false)); $w.Write($x); $w.Dispose(); $z.Dispose()
    $two = $pp.Presentations.Open($f2, 0, 0, -1); $script:count++
    Say "ORDER file: language $($way[0]) $($way[1] -replace '[<>/]', '') | slide 7 | $(Order $two.Slides.Item(7)) | $(Stored $f2 7)"
    ReadSlide $two.Slides.Item(7) "file: language $($way[0]) $($way[1] -replace '[<>/]', '')" 'word'
    $two.Saved = -1; $two.Close()
  } catch { Say "ORDER file: language $($way[0]) | NOT MADE: $($_.Exception.Message)" }
}
$pres.Saved = -1; try { $pp.Quit() } catch { }; Get-Process POWERPNT -ErrorAction SilentlyContinue | Stop-Process -Force
# Excel: the same word in a cell and in a text box of the sheet, beside Arabic, as a picture of the screen.
try {
  $xl = New-Object -ComObject Excel.Application; $xl.Visible = $true; Start-Sleep -Seconds 8
  foreach ($one in Get-Process EXCEL) { $closed = [Keys6]::CloseDialogs([uint32]$one.Id); if ($closed) { Say "dialog closed: $closed"; Start-Sleep -Seconds 3 } }
  $xl.WindowState = -4137; $sheet = $xl.Workbooks.Add().Worksheets.Item(1); $xl.ActiveWindow.Zoom = 100; $sheet.Columns.Item(1).ColumnWidth = 60; $n = 1
  foreach ($pair in @(@($kit, 'RLI Sans'), @("$kit 20 $sal", 'RLI Sans'), @('643 62A 627 628', 'Arial'))) { $c = $sheet.Cells.Item($n, 1); $c.Value2 = Text $pair[0]; $c.Font.Name = $pair[1]; $c.Font.Size = 30; $n++ }
  $n = 0; foreach ($pair in @(@("$kit 20 $sal", 'RLI Sans'), @('643 62A 627 628', 'Arial'))) { $b = $sheet.Shapes.AddTextbox(1, 20, 150 + 70 * $n, 400, 60); $b.TextFrame2.TextRange.Text = Text $pair[0]; $b.TextFrame2.TextRange.Font.Size = 30
    foreach ($f in 'Name', 'NameAscii', 'NameOther', 'NameComplexScript') { try { $b.TextFrame2.TextRange.Font.$f = $pair[1] } catch { } }; $n++ }
  [void][Keys6]::ToFront([IntPtr]$xl.Hwnd); Start-Sleep -Seconds 3
  Add-Type -AssemblyName System.Drawing, System.Windows.Forms
  $a = [Windows.Forms.Screen]::PrimaryScreen.Bounds; $m = New-Object Drawing.Bitmap $a.Width, $a.Height; $g = [Drawing.Graphics]::FromImage($m); $g.CopyFromScreen(0, 0, 0, 0, $m.Size)
  $ms = New-Object IO.MemoryStream; $m.Save($ms, [Drawing.Imaging.ImageFormat]::Png)
  Say 'PICTURE excel begins'; Say ([Convert]::ToBase64String($ms.ToArray())); Say 'PICTURE excel ends'
  $xl.DisplayAlerts = $false; $xl.Quit()
} catch { Say "EXCEL | NOT MADE: $($_.Exception.Message)" }
Get-Process EXCEL -ErrorAction SilentlyContinue | Stop-Process -Force
