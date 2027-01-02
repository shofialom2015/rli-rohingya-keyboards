# Measuring only, on a throwaway test machine: what makes Windows' lent language number (0x2000) stand for Rohingya,
# right to left, instead of English, and where the name in Settings comes from. Nothing of the keyboard is installed.
# The idea under test: Windows answers the question "which locale is 0x2000" with a region-level locale (for N'Ko, kept
# as "nqo", it answers nqo-GN). Rohingya has none, so Windows falls back to English. A region-level definition of our own
# (rhg-Zzzz-001, 001 = World) would fill that gap.
param([string]$Out = 'own-language')
$ErrorActionPreference = 'Continue'
New-Item -ItemType Directory -Force $Out | Out-Null
$Out = (Resolve-Path $Out).Path
$ps = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
function Say([string]$s) { Write-Host $s }

# ---- asked in a new program each time, because a program keeps the locale answers it read first
$askFile = Join-Path $env:TEMP 'ask-language.ps1'
@'
param([string]$Label, [string]$Tag, [string]$Region)
Add-Type -TypeDefinition @"
using System; using System.Runtime.InteropServices; using System.Text;
public static class Q {
  [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] static extern int GetLocaleInfoEx(string n, uint t, StringBuilder d, int c);
  [DllImport("kernel32.dll", CharSet = CharSet.Unicode, EntryPoint = "GetLocaleInfoEx")] static extern int RawEx(string n, uint t, ushort[] d, int c);
  [DllImport("kernel32.dll", CharSet = CharSet.Unicode, EntryPoint = "GetLocaleInfoW")] static extern int RawId(uint id, uint t, ushort[] d, int c);
  [DllImport("kernel32.dll", CharSet = CharSet.Unicode, EntryPoint = "GetLocaleInfoW")] static extern int TextId(uint id, uint t, StringBuilder d, int c);
  [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] static extern int LCIDToLocaleName(uint id, StringBuilder n, int c, uint f);
  [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] static extern uint LocaleNameToLCID(string n, uint f);
  [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] static extern int ResolveLocaleName(string n, StringBuilder r, int c);
  [DllImport("winlangdb.dll", CharSet = CharSet.Unicode)] static extern int GetLanguageNames(string l, StringBuilder a, StringBuilder e, StringBuilder o, StringBuilder s);
  static string Sig(ushort[] d, int got) { if (got < 8) return "none"; uint u = (uint)d[6] | ((uint)d[7] << 16); return ((u & 0x08000000) != 0 ? "SET" : "not set"); }
  static string Num(ushort[] d, int got) { return got > 0 ? (((uint)d[0]) | ((uint)d[1] << 16)).ToString() : "none"; }
  public static string ById(uint id) {
    var n = new StringBuilder(90); int a = LCIDToLocaleName(id, n, 90, 0); var m = new StringBuilder(90); int b = LCIDToLocaleName(id, m, 90, 0x08000000);
    var r = new ushort[4]; int rg = RawId(id, 0x20000070, r, 4); var s = new ushort[16]; int sg = RawId(id, 0x58, s, 16); var t = new StringBuilder(200); TextId(id, 0x72, t, 200);
    return "number 0x" + id.ToString("X4") + " = [" + (a > 0 ? n.ToString() : "none") + "] neutral allowed [" + (b > 0 ? m.ToString() : "none") + "] name [" + t + "] reading layout " + Num(r, rg) + " bit123 " + Sig(s, sg); }
  public static string ByName(string l) {
    var r = new ushort[4]; int rg = RawEx(l, 0x20000070, r, 4); var s = new ushort[16]; int sg = RawEx(l, 0x58, s, 16); var t = new StringBuilder(200); GetLocaleInfoEx(l, 0x72, t, 200);
    var z = new StringBuilder(90); ResolveLocaleName(l, z, 90); var w = new StringBuilder(200); GetLocaleInfoEx(l, 0x2, w, 200); var q = new StringBuilder(200); GetLocaleInfoEx(l, 0x6C, q, 200);
    return "[" + l + "] gives number 0x" + LocaleNameToLCID(l, 0x08000000).ToString("X4") + " resolves [" + z + "] name [" + t + "] shown [" + w + "] scripts [" + q + "] reading layout " + Num(r, rg) + " bit123 " + Sig(s, sg); }
  public static string Db(string l) { var a = new StringBuilder(512); var e = new StringBuilder(512); var o = new StringBuilder(512); var s = new StringBuilder(512); int h = GetLanguageNames(l, a, e, o, s); return "database 0x" + h.ToString("X8") + " own [" + a + "] english [" + e + "] local [" + o + "] script [" + s + "]"; }
}
"@
$number = 0x2000
$p = "HKCU:\Control Panel\International\User Profile"
foreach ($k in Get-ChildItem $p -ErrorAction SilentlyContinue) {
  $v = Get-ItemProperty $k.PSPath
  "ASK | $Label | list key $($k.PSChildName): number $(if ($v.TransientLangId) { '0x{0:X4}' -f $v.TransientLangId } else { 'none' }), cached name [$($v.CachedLanguageName)]"
  if ($v.TransientLangId) { $number = [int]$v.TransientLangId }
}
"ASK | $Label | Languages: $((Get-ItemProperty $p).Languages -join ', ')"
"ASK | $Label | $([Q]::ById($number))"
foreach ($n in @($Tag, $Region) | Where-Object { $_ }) { "ASK | $Label | $([Q]::ByName($n))"; "ASK | $Label | $n $([Q]::Db($n))" }
try { [void][Windows.Globalization.Language, Windows.Globalization, ContentType = WindowsRuntime]; $l = [Windows.Globalization.Language]::new($Tag); "ASK | $Label | Windows.Globalization $Tag name [$($l.DisplayName)] own [$($l.NativeName)] direction $($l.LayoutDirection)" } catch { "ASK | $Label | Windows.Globalization: $($_.Exception.Message)" }
'@ | Set-Content $askFile -Encoding UTF8
# an empty argument would be dropped on the way to the new program, so it is left out
function Ask($label, $tag, $region) { $a = @('-Label', $label, '-Tag', $tag); if ($region) { $a += '-Region', $region }; & $ps -NoProfile -ExecutionPolicy Bypass -File $askFile @a | ForEach-Object { Write-Host $_ } }

# ---- a definition, made with Windows' own builder in a program of its own; kind: none = region level, neutral = language level
$defFile = Join-Path $env:TEMP 'define-language.ps1'
@'
param([string]$Label, [string]$Name, [string]$Kind, [string]$Base, [string]$Signature, [switch]$Out)
Add-Type -AssemblyName sysglobl
try {
  if ($Out) { [Globalization.CultureAndRegionInfoBuilder]::Unregister($Name); "DEF | $Label | [$Name] taken out"; exit 0 }
  $b = New-Object Globalization.CultureAndRegionInfoBuilder $Name, ([Globalization.CultureAndRegionModifiers]$Kind)
  $b.LoadDataFromCultureInfo((New-Object Globalization.CultureInfo $(if ($Base) { $Base } else { $Name })))
  $steps = @{
    english = { $b.CultureEnglishName = 'Rohingya' }; native = { $b.CultureNativeName = 'Rohingya' }; rtl = { $b.IsRightToLeft = $true }
    region = { if ($Kind -notmatch 'Neutral') { $b.RegionEnglishName = 'World'; $b.RegionNativeName = 'World' } }
  }
  foreach ($k in $steps.Keys) { try { & $steps[$k] } catch { "DEF | $Label | $k not set: $($_.Exception.Message)" } }
  $f = Join-Path $env:TEMP ("def-{0}.ldml" -f [Guid]::NewGuid().ToString('N'))
  $b.Save($f)
  $t = [IO.File]::ReadAllText($f)
  $t = [regex]::Replace($t, '(<msLocale:(?:englishLanguage|nativeLanguage) type=")[^"]*(")', '${1}Rohingya${2}')
  if ($Signature) {
    # the right-to-left mark of a locale's font signature, as Windows' own builder writes it for a right-to-left language
    $sb = New-Object Globalization.CultureAndRegionInfoBuilder $Name, ([Globalization.CultureAndRegionModifiers]$Kind)
    $sb.LoadDataFromCultureInfo((New-Object Globalization.CultureInfo $Signature)); $sf = "$f.sig"; $sb.Save($sf)
    $block = [regex]::Match([IO.File]::ReadAllText($sf), '(?s)<msLocale:fontSignature>.*?</msLocale:fontSignature>').Value
    foreach ($l in $block -split "`r?`n") { "SIG | $Label | of $Signature | $($l.Trim())" }
    $mine = [regex]::Match($t, '(?s)<msLocale:fontSignature>.*?</msLocale:fontSignature>').Value
    foreach ($l in $mine -split "`r?`n") { "SIG | $Label | before | $($l.Trim())" }
    $t = $t.Replace($mine, $block)
  }
  [IO.File]::WriteAllText($f, $t)
  foreach ($l in @(Get-Content $f | Where-Object { $_ -match 'direction|msLocale:(culture|english|parent|keyboard)' } | Select-Object -First 20)) { "LDML | $Label | $($l.Trim())" }
  [Globalization.CultureAndRegionInfoBuilder]::CreateFromLdml($f).Register()
  "DEF | $Label | [$Name] ($Kind, data of [$Base]) registered"
} catch { $e = $_.Exception; while ($e.InnerException) { $e = $e.InnerException }; "DEF | $Label | [$Name] ($Kind) FAILED: $($e.Message)" }
'@ | Set-Content $defFile -Encoding UTF8
$env:OWN_OUT = $Out
function Add-Definition($label, $name, $kind, $base, $signature) { $a = @('-Label', $label, '-Name', $name, '-Kind', $kind); if ($base) { $a += '-Base', $base }; if ($signature) { $a += '-Signature', $signature }; & $ps -NoProfile -ExecutionPolicy Bypass -File $defFile @a | ForEach-Object { Write-Host $_ } }
function Remove-Definition($label, $name) { & $ps -NoProfile -ExecutionPolicy Bypass -File $defFile -Label $label -Name $name -Kind None -Out | ForEach-Object { Write-Host $_ } }
function Add-Lang($tag) { & $ps -NoProfile -Command "`$l = Get-WinUserLanguageList; `$l.Insert(1, '$tag'); Set-WinUserLanguageList `$l -Force -WarningAction SilentlyContinue"; Start-Sleep -Seconds 2 }
function Reset-List { & $ps -NoProfile -Command "Set-WinUserLanguageList en-US -Force -WarningAction SilentlyContinue"; Start-Sleep -Seconds 2 }

Say "OWN | Windows $((Get-CimInstance Win32_OperatingSystem).Caption) $([Environment]::OSVersion.Version)"
Reset-List
# First run (2 Jan 2027): with NO definition Windows already lets 0x2000 stand for rhg-Zzzz-001 (left to right); N'Ko: nqo-GN,
# right to left, bit 123 set. Our present definition (language level, replacement) is what turns the answer into en-US.
# So now: the region-level locale rhg-Zzzz-001 itself is replaced, right to left.
# Second run: with it replaced, 0x2000 = rhg-Zzzz-001, right to left. Bit 123 is still unset, and N'Ko's data as a whole sets it
# but breaks the number. So: our own data with only the font signature taken from N'Ko (no Arabic anywhere).
$L = 'rhg-Zzzz'; $R = 'rhg-Zzzz-001'
Add-Lang $L
Add-Definition 'W1' $R 'Replacement' '' 'nqo-GN'; Ask 'W1 list rhg-Zzzz, region level with signature' $L $R
Reset-List; Add-Lang $L; Ask 'W1b language added after the definition' $L $R
Reset-List; Add-Lang $R; Ask 'W2 list holds rhg-Zzzz-001, added after the definition' $R $L
Remove-Definition 'W2' $R; Ask 'W2b definition out' $R $L
Add-Definition 'W3' $R 'Replacement' '' 'nqo-GN'; Ask 'W3 list holds rhg-Zzzz-001, definition added after' $R $L
Remove-Definition 'W3' $R; Reset-List
# both levels: today's language level first, then the region level
Add-Lang $L; Add-Definition 'W4' $L 'Neutral, Replacement' '' ''; Ask 'W4 language level only (today)' $L $R
Add-Definition 'W5' $R 'Replacement' '' 'nqo-GN'; Ask 'W5 both levels' $L $R
Remove-Definition 'W5' $R; Remove-Definition 'W5' $L; Reset-List; Remove-Definition 'W5' $L; Remove-Definition 'W5' $R
Say 'OWN | done'
exit 0

# ---- the name in Settings: read from the page itself
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes, System.Windows.Forms, System.Drawing
function Read-Settings($label) {
  Get-Process SystemSettings -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue; Start-Sleep -Seconds 2
  Start-Process 'ms-settings:regionlanguage'; Start-Sleep -Seconds 14
  try {
    $root = [Windows.Automation.AutomationElement]::RootElement
    $all = $root.FindAll([Windows.Automation.TreeScope]::Descendants, [Windows.Automation.Condition]::TrueCondition)
    $names = @($all | ForEach-Object { try { $_.Current.Name } catch {} } | Where-Object { $_ } | Select-Object -Unique -First 120)
    Say "SETTINGS | $label | on the page: [$($names -join '] [')]"
  } catch { Say "SETTINGS | $label | not read: $($_.Exception.Message)" }
  $b = [Windows.Forms.Screen]::PrimaryScreen.Bounds; $bmp = New-Object Drawing.Bitmap $b.Width, $b.Height; $g = [Drawing.Graphics]::FromImage($bmp); $g.CopyFromScreen(0, 0, 0, 0, $b.Size); $bmp.Save((Join-Path $Out "$($label -replace '[^A-Za-z0-9]', '-').png")); $g.Dispose(); $m = New-Object IO.MemoryStream; $bmp.Save($m, [Drawing.Imaging.ImageFormat]::Jpeg); Say "PICTURE $label begins"; Say ([Convert]::ToBase64String($m.ToArray())); Say "PICTURE $label ends"; $bmp.Dispose()
}
$key = 'HKCU:\Control Panel\International\User Profile\rhg-Zzzz'
Add-Lang 'rhg-Zzzz'; Read-Settings 'S1 as Windows writes it'
Set-ItemProperty $key CachedLanguageName 'Rohingya'; Read-Settings 'S2 cached name set to Rohingya'
Say "SETTINGS | cached name after Settings was open: [$((Get-ItemProperty $key).CachedLanguageName)]"
& $ps -NoProfile -Command "`$l = Get-WinUserLanguageList; `$l.Add('fr-FR'); Set-WinUserLanguageList `$l -Force -WarningAction SilentlyContinue"; Start-Sleep -Seconds 2
Say "SETTINGS | cached name after another language was added: [$((Get-ItemProperty $key).CachedLanguageName)], number $((Get-ItemProperty $key).TransientLangId)"
Say "SETTINGS | list still reads: $((& $ps -NoProfile -Command "(Get-WinUserLanguageList).LanguageTag -join ', '"))"
Read-Settings 'S3 after another language was added'
Get-Process SystemSettings -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
Say 'OWN | done'
exit 0
