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
      <ExcludeApp ID="Access" /><ExcludeApp ID="Excel" /><ExcludeApp ID="Groove" /><ExcludeApp ID="Lync" /><ExcludeApp ID="OneDrive" />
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
$texts = [ordered]@{
  'two words'               = "$kit 20 $sal"
  'English, then two words' = "61 62 20 $kit 20 $sal"
  'two words, then English' = "$kit 20 $sal 20 61 62"
}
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
$ways = [ordered]@{
  'as it is'                                 = { }
  'paragraph right to left'                  = { param($t) $t.ParagraphFormat.TextDirection = 2 }
  'text marked right to left (RtlRun)'       = { param($t) $t.RtlRun() }
  'paragraph right to left, then RtlRun'     = { param($t) $t.ParagraphFormat.TextDirection = 2; $t.RtlRun() }
  'compare only: a mark between the words'   = { param($t, $name) $t.ParagraphFormat.TextDirection = 2; $at = ([string]$t.Text).IndexOf([char]::ConvertFromUtf32(0x10D0F)); [void]$t.Characters($at + 1, 0).InsertBefore([string][char]0x200F) }
}
foreach ($way in $ways.Keys) {
  foreach ($name in $texts.Keys) {
    try {
      $script:count++; $s = $pres.Slides.Add($pres.Slides.Count + 1, 12); $b = $s.Shapes.AddTextbox(1, 30, 120, 880, 160)
      $t = $b.TextFrame.TextRange; $t.Text = Text $texts[$name]; $t.Font.Size = 60
      foreach ($f in 'Name', 'NameAscii', 'NameOther', 'NameComplexScript') { try { $t.Font.$f = 'RLI Sans' } catch { } }
      & $ways[$way] $t $name
      ReadSlide $s $way $name
    } catch { Say "PP $way | $name | NOT MADE: $($_.Exception.Message)" }
  }
}
# the file format's own "right to left run" (a:rtl), written into the file: does PowerPoint keep and follow it?
$file = Join-Path $work 'a.pptx'; $pres.SaveCopyAs($file)
foreach ($n in 1..$pres.Slides.Count) { Say "STORED slide $n | $(Stored $file $n)" }
foreach ($kind in '<a:rtl/>', '<a:rtl val="1"/>') {
  try {
    $f2 = Join-Path $work ("b{0}.pptx" -f $kind.Length); Copy-Item $file $f2
    $z = [IO.Compression.ZipFile]::Open($f2, 'Update')
    foreach ($n in 4, 5, 6) {
      $e = $z.GetEntry("ppt/slides/slide$n.xml"); $r = New-Object IO.StreamReader($e.Open()); $x = $r.ReadToEnd(); $r.Dispose(); $e.Delete()
      $x = [regex]::Replace($x, '</a:rPr>', "$kind</a:rPr>")
      $w = New-Object IO.StreamWriter($z.CreateEntry("ppt/slides/slide$n.xml").Open(), (New-Object Text.UTF8Encoding $false)); $w.Write($x); $w.Dispose()
    }
    $z.Dispose()
    $two = $pp.Presentations.Open($f2, 0, 0, -1); $i = 4
    foreach ($name in $texts.Keys) { $script:count++; ReadSlide $two.Slides.Item($i) "paragraph right to left, file says $($kind -replace '[<>/]', '')" $name; $i++ }
    $back = Join-Path $work ("c{0}.pptx" -f $kind.Length); $two.SaveCopyAs($back); Say "STORED again after $($kind -replace '[<>]', '') | $(Stored $back 4)"
    $two.Saved = -1; $two.Close()
  } catch { Say "PP file $($kind -replace '[<>]', '') | NOT MADE: $($_.Exception.Message)" }
}
$pres.Saved = -1; try { $pp.Quit() } catch { }; Get-Process POWERPNT -ErrorAction SilentlyContinue | Stop-Process -Force
