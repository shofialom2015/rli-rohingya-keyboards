# Measuring only: what Windows reports about the Rohingya language the keyboard stands under. It shows whether
# Windows already calls the language right to left (reading layout, and bit 123 of the locale's font signature, the
# way Microsoft documents for telling a right-to-left locale) and what Setup's definition of the language holds.
# Changes nothing. Run after Setup.
Add-Type -TypeDefinition @'
using System; using System.Runtime.InteropServices; using System.Text;
public static class Loc {
  [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] static extern int GetLocaleInfoEx(string name, uint type, StringBuilder data, int n);
  [DllImport("kernel32.dll", CharSet = CharSet.Unicode, EntryPoint = "GetLocaleInfoEx")] static extern int GetLocaleInfoExRaw(string name, uint type, ushort[] data, int n);
  [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] static extern int LCIDToLocaleName(uint lcid, StringBuilder name, int n, uint flags);
  public static string Text(string name, uint type) { var b = new StringBuilder(200); return GetLocaleInfoEx(name, type, b, 200) > 0 ? b.ToString() : "(none, error " + Marshal.GetLastWin32Error() + ")"; }
  public static string Reading(string name) { var d = new ushort[4]; return GetLocaleInfoExRaw(name, 0x20000070 /* LOCALE_IREADINGLAYOUT | LOCALE_RETURN_NUMBER */, d, 4) > 0 ? (((uint)d[0]) | ((uint)d[1] << 16)).ToString() : "(none)"; }
  public static string Bit123(string name) { var d = new ushort[16]; int got = GetLocaleInfoExRaw(name, 0x58 /* LOCALE_FONTSIGNATURE */, d, 16); if (got < 8) return "(none)"; uint usb3 = (uint)d[6] | ((uint)d[7] << 16); return ((usb3 & 0x08000000) != 0 ? "set" : "NOT set") + " (usb3 0x" + usb3.ToString("X8") + ")"; }
  public static string Name(uint lcid) { var b = new StringBuilder(90); return LCIDToLocaleName(lcid, b, 90, 0x08000000 /* LOCALE_ALLOW_NEUTRAL_NAMES */) > 0 ? b.ToString() : "(none)"; }
}
'@
$list = @(Get-WinUserLanguageList)
Write-Host "LOCALE | language list: $(($list | ForEach-Object { "$($_.LanguageTag) [$($_.InputMethodTips -join ',')]" }) -join ' ; ')"
$names = @('rhg-Zzzz', 'rhg-Rohg', 'rhg', [Loc]::Name(0x2000), 'ar-SA', 'en-US') | Select-Object -Unique
Write-Host "LOCALE | language number 0x2000 stands for: $([Loc]::Name(0x2000))"
foreach ($n in $names) {
  Write-Host "LOCALE | $n | English name: $([Loc]::Text($n, 0x72)) | reading layout (1 = right to left): $([Loc]::Reading($n)) | font signature bit 123 (right to left): $([Loc]::Bit123($n))"
}
try {
  Add-Type -AssemblyName sysglobl
  $c = New-Object Globalization.CultureInfo 'rhg-Zzzz'
  Write-Host "LOCALE | .NET rhg-Zzzz: name [$($c.EnglishName)] right to left: $($c.TextInfo.IsRightToLeft)"
  $b = New-Object Globalization.CultureAndRegionInfoBuilder 'rhg-Zzzz-x-probe', ([Globalization.CultureAndRegionModifiers]'Neutral')
  $b.LoadDataFromCultureInfo($c)
  $f = Join-Path $env:TEMP 'rhg-probe.ldml'; Remove-Item $f -ErrorAction SilentlyContinue; $b.Save($f)
  $all = @(Get-Content $f); $in = $false
  $lines = @(foreach ($l in $all) { if ($l -match '<msLocale:fontSignature') { $in = $true }; if ($in -or $l -match 'readingLayout|RightToLeft|direction|textInfo') { $l }; if ($l -match '</msLocale:fontSignature') { $in = $false } })
  Write-Host "LOCALE | definition lines about direction and font signature: $($lines.Count)"
  foreach ($l in $lines) { Write-Host "LOCALE | ldml | $($l.Trim())" }
  Remove-Item $f -ErrorAction SilentlyContinue
} catch { Write-Host "LOCALE | .NET reading not made: $($_.Exception.Message)" }
$sl = Join-Path $env:ProgramData 'RLI Rohingya Phonetic\setup.log'
if (Test-Path $sl) { Get-Content $sl | Where-Object { $_ -match 'language name|language:' } | ForEach-Object { Write-Host "LOCALE | setup.log | $_" } }
$cl = Get-Item 'HKLM:\SYSTEM\CurrentControlSet\Control\Nls\CustomLocale' -ErrorAction SilentlyContinue
Write-Host "LOCALE | custom locales registered: $(if ($cl) { ($cl.GetValueNames() | ForEach-Object { "$_=$($cl.GetValue($_))" }) -join ' ; ' } else { 'none' })"
