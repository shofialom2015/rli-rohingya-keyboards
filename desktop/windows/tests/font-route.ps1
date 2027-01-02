# How Windows itself chooses a font and a direction for Arabic, Urdu and Rohingya on this machine. Read only:
# nothing is changed. Run after Setup, so that RLI Sans is installed.
param([string]$Program)
$ErrorActionPreference = 'Continue'
function Say([string]$s) { Write-Host $s }
Say "ROUTE machine | $((Get-CimInstance Win32_OperatingSystem).Caption) build $([Environment]::OSVersion.Version.Build) $env:PROCESSOR_ARCHITECTURE"
# 1. DirectWrite's own choice (the text system of Windows 11 Notepad, Settings and most new programs)
if ($Program -and (Test-Path $Program)) { & $Program | ForEach-Object { Say $_ } } else { Say 'ROUTE | the DirectWrite program is not here' }
# 2. The fonts Windows recommends to programs for a language (Windows.Globalization.Fonts)
foreach ($tag in 'en-US', 'ar', 'ar-SA', 'ur', 'ur-PK', 'fa', 'rhg', 'rhg-Rohg', 'rhg-Zzzz') {
  try {
    $g = [Windows.Globalization.Fonts.LanguageFontGroup, Windows.Globalization, ContentType = WindowsRuntime]::new($tag)
    Say "ROUTE recommended fonts | $tag | text in windows: $($g.UITextFont.FontFamily) | document text: $($g.DocumentBodyTextFont.FontFamily) | traditional document: $($g.TraditionalDocumentFont.FontFamily) | modern document: $($g.ModernDocumentFont.FontFamily)"
  } catch { Say "ROUTE recommended fonts | $tag | refused: $($_.Exception.Message)" }
}
# 3. The lists the older text systems read (GDI and Uniscribe): linked fonts, substitutes, fallback for the high planes
foreach ($k in 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\FontLink\SystemLink', 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\LanguagePack\SurrogateFallback', 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\LanguagePack\DataStore_V1.0\DisableFontFallback') {
  if (-not (Test-Path $k)) { Say "ROUTE list | $k | not on this machine"; continue }
  $p = Get-ItemProperty $k
  foreach ($n in @($p.PSObject.Properties | Where-Object { $_.Name -notmatch '^PS' } | ForEach-Object { $_.Name })) {
    if ($k -match 'SystemLink' -and $n -notmatch '^(Segoe UI|Tahoma|Microsoft Sans Serif|Calibri|Arial)$') { continue }
    Say "ROUTE list | $k | $n = $(@($p.$n) -join ' ; ')"
  }
  foreach ($sub in @(Get-ChildItem $k -ErrorAction SilentlyContinue)) { Say "ROUTE list | $k | key $($sub.PSChildName): $(@((Get-ItemProperty $sub.PSPath).PSObject.Properties | Where-Object { $_.Name -notmatch '^PS' } | ForEach-Object { "$($_.Name)=$($_.Value)" }) -join ' ; ')" }
}
# 4. The fonts on this machine that hold Rohingya letters, as the font list of Windows names them
Add-Type -AssemblyName PresentationCore
$with = @()
foreach ($f in [Windows.Media.Fonts]::SystemFontFamilies) {
  foreach ($t in $f.GetTypefaces()) { $gt = $null; if ($t.TryGetGlyphTypeface([ref]$gt) -and $gt.CharacterToGlyphMap.ContainsKey(0x10D11)) { $with += "$($f.Source) ($([IO.Path]::GetFileName($gt.FontUri.LocalPath)))"; break } }
}
Say "ROUTE fonts with Rohingya letters | $($with -join ' ; ')"
