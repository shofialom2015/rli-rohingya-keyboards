# Gives Windows a region-level entry for Rohingya: rhg-Zzzz-001 (001 = World), named Rohingya, right to left, with the
# right-to-left mark of the font signature that Windows' own right-to-left languages carry. Windows answers the question
# "which language is this keyboard's lent number" with the region-level entry. Made with Windows' own builder (administrator).
# The language-level definition of rhg-Zzzz must not stand beside it: that one turns the answer into English.
# Made while the language stands in the list: Windows then counts the tag as known, and the definition replaces its empty one.
param([switch]$Out, [string]$Name = 'rhg-Zzzz-001', [string]$Kind = 'Replacement', [string]$Specific, [string]$Scripts, [string]$Parent)
Add-Type -AssemblyName sysglobl
try {
  if ($Out) { foreach ($n in $Name -split '\+') { [Globalization.CultureAndRegionInfoBuilder]::Unregister($n); "REGION | [$n] taken out" }; exit 0 }
  $b = New-Object Globalization.CultureAndRegionInfoBuilder $Name, ([Globalization.CultureAndRegionModifiers]$Kind)
  $b.LoadDataFromCultureInfo((New-Object Globalization.CultureInfo $Name))
  if ($Kind -eq 'None') {          # an addition at region level needs a region of its own: World
    $b.LoadDataFromRegionInfo([Globalization.RegionInfo]'US')
    $b.TwoLetterISORegionName = '001'; $b.ThreeLetterISORegionName = 'ZZZ'; $b.ThreeLetterWindowsRegionName = 'ZZZ'
  }
  $b.CultureEnglishName = 'Rohingya'; $b.CultureNativeName = 'Rohingya'
  if ($Kind -notmatch 'Neutral') { $b.RegionEnglishName = 'World'; $b.RegionNativeName = 'World' }
  $b.IsRightToLeft = $true
  $f = Join-Path $env:TEMP ("rohingya-{0}.ldml" -f [Guid]::NewGuid().ToString('N'))
  $b.Save($f)
  $t = [IO.File]::ReadAllText($f)
  $t = [regex]::Replace($t, '(<msLocale:(?:englishLanguage|nativeLanguage) type=")[^"]*(")', '${1}Rohingya${2}')
  $t = ([regex]'</msLocale:unicodeRanges>').Replace($t, '<msLocale:layoutProgress type="horizontalRightToLeft" /></msLocale:unicodeRanges>', 1)
  # a language-level definition names its region-level one; without it Windows has no answer for the lent number
  if ($Specific) { $t = [regex]::Replace($t, '\s*<msLocale:specificCultureName type="[^"]*" />', ''); $t = ([regex]'(<msLocale:cultureAndRegionModifier type="neutral" />)').Replace($t, ('$1<msLocale:specificCultureName type="' + $Specific + '" />'), 1) }
  # a region level counts as a child of the language level that it names as its parent, and Windows then refuses to take that one out first
  if ($Parent) { $t = [regex]::Replace($t, '<msLocale:parentName type="[^"]*" />', ('<msLocale:parentName type="' + $Parent + '" />')) }
  # the scripts the language is written in, as Windows reports them to programs
  if ($Scripts) {
    $t = [regex]::Replace($t, '(?s)<msLocale:scripts>.*?</msLocale:scripts>|<msLocale:scripts />', '')
    $list = -join ($Scripts -split ';' | ForEach-Object { '<msLocale:script type="' + $_ + '" />' })
    $t = ([regex]'</msLocale:fontSignature>').Replace($t, ('</msLocale:fontSignature><msLocale:scripts>' + $list + '</msLocale:scripts>'), 1)
  }
  [IO.File]::WriteAllText($f, $t)
  "REGION | [$Name] written: $(([regex]::Matches($t, '<msLocale:(?:cultureAndRegionInfoName|cultureAndRegionModifier|specificCultureName|parentName|layoutProgress|script|textInfoName|sortName|consoleFallbackName) [^>]*>') | ForEach-Object Value) -join ' ' -replace 'msLocale:', '')"
  [Globalization.CultureAndRegionInfoBuilder]::CreateFromLdml($f).Register()
  Remove-Item $f -ErrorAction SilentlyContinue
  "REGION | [$Name] ($Kind) registered"; exit 0
} catch { $e = $_.Exception; while ($e.InnerException) { $e = $e.InnerException }; "REGION | [$Name] FAILED: $($e.Message)"; exit 1 }
