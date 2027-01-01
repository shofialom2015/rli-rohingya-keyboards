# Trial: does Windows show a language by a name of our own once a custom locale is registered for its tag?
# Runs on a throw-away test machine only. Windows PowerShell 5.1, administrator.
#   language-name-trial.ps1 -Step read      prints what Windows says about the tags
#   language-name-trial.ps1 -Step register  registers the custom locales
#   language-name-trial.ps1 -Step list      adds the tag to the user's language list and prints the list
param([ValidateSet('read', 'register', 'list', 'entry', 'picture', 'apply', 'before', 'command', 'show', 'control', 'define', 'add', 'picker', 'replace', 'region', 'append', 'drop', 'tipoff', 'tipon', 'screens', 'shell')][string]$Step = 'read', [string[]]$Tags = @('rhg-Rohg', 'rhg-Rohg-MM', 'rhg'), [string]$Name = 'screen')

$known = 'rhg', 'rhg-Rohg', 'rhg-Rohg-MM', 'qaa-Latn'

Add-Type -Namespace Trial -Name Nls -MemberDefinition @'
[DllImport("kernel32.dll", CharSet = CharSet.Unicode)]
public static extern int GetLocaleInfoEx(string name, uint type, System.Text.StringBuilder data, int size);
[DllImport("kernel32.dll", CharSet = CharSet.Unicode)]
public static extern int LocaleNameToLCID(string name, uint flags);
[DllImport("kernel32.dll", CharSet = CharSet.Unicode)]
public static extern bool IsValidLocaleName(string name);
[DllImport("kernel32.dll", CharSet = CharSet.Unicode)]
public static extern int LCIDToLocaleName(uint id, System.Text.StringBuilder name, int size, uint flags);
[DllImport("kernel32.dll", CharSet = CharSet.Unicode)]
public static extern int ResolveLocaleName(string name, System.Text.StringBuilder resolved, int size);
'@

function LocaleText([string]$tag, [uint32]$type) {
    $b = New-Object System.Text.StringBuilder 256
    if ([Trial.Nls]::GetLocaleInfoEx($tag, $type, $b, 256) -gt 0) { $b.ToString() } else { '(none)' }
}

function Read-Tags {
    foreach ($id in 0x2000, 0x2400, 0x2800, 0x2C00, 0x1000, 0x3000) {
        $b = New-Object System.Text.StringBuilder 96
        $n = [Trial.Nls]::LCIDToLocaleName($id, $b, 96, 0)
        'number 0x{0:X4} is [{1}]' -f $id, $(if ($n -gt 0) { $b.ToString() } else { '(none)' })
    }
    foreach ($t in $known) {
        $b = New-Object System.Text.StringBuilder 96
        $n = [Trial.Nls]::ResolveLocaleName($t, $b, 96)
        "resolve $t gives [$(if ($n -gt 0) { $b.ToString() } else { '(none)' })]"
    }
    [void][Windows.Globalization.Language, Windows.Globalization, ContentType = WindowsRuntime]
    foreach ($t in $known) {
        $shown = '(refused)'; $side = '(refused)'
        try { $l = New-Object Windows.Globalization.Language $t; $shown = $l.DisplayName; $side = $l.LayoutDirection } catch {}
        $culture = '(none)'; $rtl = '(none)'
        try { $c = New-Object Globalization.CultureInfo $t; $culture = $c.DisplayName; $rtl = $c.TextInfo.IsRightToLeft } catch {}
        '{0}: list name [{1}] direction {2}; valid {3}; number 0x{4:X4}; display [{5}]; English [{6}]; native [{7}]; reading layout {8}; culture [{9}] right-to-left {10}' -f `
            $t, $shown, $side, [Trial.Nls]::IsValidLocaleName($t), [Trial.Nls]::LocaleNameToLCID($t, 0),
            (LocaleText $t 0x02), (LocaleText $t 0x72), (LocaleText $t 0x73), (LocaleText $t 0x70), $culture, $rtl
    }
}

switch ($Step) {
    'read' { Read-Tags }
    'register' {
        Add-Type -AssemblyName sysglobl
        $plans = @(
            @{ Tag = 'rhg';         Kind = [Globalization.CultureAndRegionModifiers]::Neutral },
            @{ Tag = 'rhg-Rohg';    Kind = [Globalization.CultureAndRegionModifiers]::Neutral },
            @{ Tag = 'rhg-Rohg-MM'; Kind = [Globalization.CultureAndRegionModifiers]::None }
        )
        foreach ($p in $plans) {
            try {
                $b = New-Object Globalization.CultureAndRegionInfoBuilder $p.Tag, $p.Kind
                $b.LoadDataFromCultureInfo([Globalization.CultureInfo]::InvariantCulture)
                if ($p.Kind -eq [Globalization.CultureAndRegionModifiers]::None) {
                    $b.LoadDataFromRegionInfo((New-Object Globalization.RegionInfo 'MM'))
                    $b.Parent = [Globalization.CultureInfo]::InvariantCulture
                }
                $b.CultureEnglishName = 'Rohingya'
                $b.CultureNativeName = 'Rohingya'
                $b.ThreeLetterISOLanguageName = 'rhg'
                $b.TwoLetterISOLanguageName = 'rhg'
                $b.ThreeLetterWindowsLanguageName = 'RHG'
                $b.IsRightToLeft = $true
                # The language's own name is not a property of the builder: it is set in the saved definition.
                $file = Join-Path $env:TEMP "$($p.Tag).ldml"
                if (Test-Path $file) { Remove-Item $file }
                $b.Save($file)
                $text = [IO.File]::ReadAllText($file)
                ([regex]::Matches($text, '<[^<>]*Invariant[^<>]*>') | ForEach-Object { "definition line $($_.Value)" })
                $text = $text.Replace('Invariant Language', 'Rohingya').Replace('Invariant Country', 'Myanmar')
                [IO.File]::WriteAllText($file, $text)
                $b = [Globalization.CultureAndRegionInfoBuilder]::CreateFromLdml($file)
                $b.Register()
                "registered $($p.Tag)"
            } catch {
                "not registered $($p.Tag): $($_.Exception.Message)"
            }
        }
        Get-ChildItem "$env:windir\Globalization" -Filter *.nlp -ErrorAction SilentlyContinue | ForEach-Object { "file $($_.Name) $($_.Length) bytes" }
    }
    'list' {
        foreach ($t in 'rhg-Rohg', 'rhg-Rohg-MM', 'rhg') {
            try {
                $new = New-WinUserLanguageList $t
                "new ${t}: tag [$($new[0].LanguageTag)] name [$($new[0].LocalizedName)] own [$($new[0].Autonym)] methods [$($new[0].InputMethodTips -join ', ')]"
            } catch { "new ${t} refused: $($_.Exception.Message)" }
            # Without a keyboard, then with a keyboard attached under each language number Windows could use.
            foreach ($tip in '', '0409:00000409', '1000:00000409', '2000:00000409') {
                $list = Get-WinUserLanguageList
                $kept = @($list | Where-Object { $_.LanguageTag -notlike 'rhg*' -and $_.LanguageTag -notlike 'qaa*' })
                $list = New-WinUserLanguageList $kept[0].LanguageTag
                try {
                    $list.Add($t)
                    if ($tip) { $list[1].InputMethodTips.Clear(); $list[1].InputMethodTips.Add($tip) }
                    Set-WinUserLanguageList $list -Force -WarningAction SilentlyContinue
                } catch { "add ${t} with [$tip] refused: $($_.Exception.Message)"; continue }
                foreach ($l in Get-WinUserLanguageList) {
                    if ($l.LanguageTag -eq 'en-US') { continue }
                    "add ${t} with [$tip]: entry tag [$($l.LanguageTag)] name [$($l.LocalizedName)] own [$($l.Autonym)] methods [$($l.InputMethodTips -join ', ')]"
                }
                if (@(Get-WinUserLanguageList).Count -lt 2) { "add ${t} with [$tip]: dropped" }
                Get-ItemProperty 'HKCU:\Control Panel\International\User Profile\*' -ErrorAction SilentlyContinue | Where-Object { $_.PSChildName -ne 'en-US' } | ForEach-Object {
                    "add ${t} with [$tip]: profile [$($_.PSChildName)] cached [$($_.CachedLanguageName)] number [$($_.TransientLangId)]"
                }
            }
        }
        foreach ($l in Get-WinUserLanguageList) {
            "entry tag [$($l.LanguageTag)] English [$($l.EnglishName)] own [$($l.Autonym)] name [$($l.LocalizedName)] methods [$($l.InputMethodTips -join ', ')]"
        }
        Get-ItemProperty 'HKCU:\Control Panel\International\User Profile\*' -ErrorAction SilentlyContinue | ForEach-Object {
            "profile [$($_.PSChildName)] cached [$($_.CachedLanguageName)] number [$($_.TransientLangId)]"
        }
        Read-Tags
    }
    'entry' {
        # The keyboard's own entry in the language list, as Setup made it, moved from the tag Windows chose for its
        # language number to the Rohingya tag. Reads what the list then says.
        $root = 'HKCU:\Control Panel\International\User Profile'
        function Show-Entries([string]$when) {
            "$when languages [$((Get-ItemProperty $root).Languages -join ', ')]"
            foreach ($l in (Get-WinUserLanguageList)) {
                "$when entry tag [$($l.LanguageTag)] name [$($l.LocalizedName)] own [$($l.Autonym)] methods [$($l.InputMethodTips -join ', ')]"
            }
            Get-ChildItem $root | ForEach-Object {
                $k = Get-ItemProperty $_.PSPath
                $values = ($k.PSObject.Properties | Where-Object { $_.Name -notlike 'PS*' } | ForEach-Object { "$($_.Name)=$($_.Value)" }) -join '; '
                "$when profile [$($_.PSChildName)] $values"
            }
        }
        Show-Entries 'setup:'
        $old = Get-ChildItem $root | Where-Object { $_.PSChildName -like 'qaa*' } | Select-Object -First 1
        if (-not $old) { 'no qaa entry found'; break }
        foreach ($tag in $Tags) {
            $from = Get-ChildItem $root | Where-Object { $_.PSChildName -like 'qaa*' -or $_.PSChildName -like 'rhg*' } | Select-Object -First 1
            Copy-Item $from.PSPath "$root\$tag" -Recurse
            Remove-Item $from.PSPath -Recurse
            Remove-ItemProperty "$root\$tag" -Name CachedLanguageName -ErrorAction SilentlyContinue
            $langs = @((Get-ItemProperty $root).Languages | ForEach-Object { if ($_ -eq $from.PSChildName) { $tag } else { $_ } })
            Set-ItemProperty $root -Name Languages -Value ([string[]]$langs) -Type MultiString
            Show-Entries "moved to ${tag}:"
        }
    }
    'picture' {
        # A picture of the screen, printed as text so that it can be read from the job's log.
        Add-Type -AssemblyName System.Windows.Forms, System.Drawing
        $area = [Windows.Forms.Screen]::PrimaryScreen.Bounds
        $shot = New-Object Drawing.Bitmap $area.Width, $area.Height
        $g = [Drawing.Graphics]::FromImage($shot)
        $g.CopyFromScreen($area.Location, [Drawing.Point]::Empty, $area.Size)
        $file = Join-Path $env:TEMP "$Name.jpg"
        $codec = [Drawing.Imaging.ImageCodecInfo]::GetImageEncoders() | Where-Object { $_.MimeType -eq 'image/jpeg' }
        $quality = New-Object Drawing.Imaging.EncoderParameters 1
        $quality.Param[0] = New-Object Drawing.Imaging.EncoderParameter ([Drawing.Imaging.Encoder]::Quality), 60L
        $shot.Save($file, $codec, $quality)
        "PICTURE $Name $($area.Width)x$($area.Height) begins"
        [Convert]::ToBase64String([IO.File]::ReadAllBytes($file), 'InsertLineBreaks')
        "PICTURE $Name ends"
    }
    'apply' {
        # The list as it stands in the registry, handed back to Windows through its own command.
        $list = Get-WinUserLanguageList
        "apply: handing over [$(($list | ForEach-Object { $_.LanguageTag }) -join ', ')]"
        Set-WinUserLanguageList $list -Force -WarningAction SilentlyContinue
        foreach ($l in (Get-WinUserLanguageList)) {
            "apply: entry tag [$($l.LanguageTag)] name [$($l.LocalizedName)] own [$($l.Autonym)] methods [$($l.InputMethodTips -join ', ')]"
        }
        Get-ChildItem 'HKCU:\Control Panel\International\User Profile' | ForEach-Object {
            $k = Get-ItemProperty $_.PSPath
            "apply: profile [$($_.PSChildName)] cached [$($k.CachedLanguageName)] number [$($k.TransientLangId)]"
        }
    }
    'screens' {
        # Pictures of the Settings page of languages and of the list that Windows+Space opens.
        Start-Process 'ms-settings:regionlanguage'
        Start-Sleep -Seconds 25
        & $PSCommandPath -Step picture -Name "$Name-settings"
        Add-Type -Namespace Trial -Name Keys -MemberDefinition '[DllImport("user32.dll")] public static extern void keybd_event(byte vk, byte scan, uint flags, System.UIntPtr extra);'
        [Trial.Keys]::keybd_event(0x5B, 0, 0, [UIntPtr]::Zero); [Trial.Keys]::keybd_event(0x20, 0, 0, [UIntPtr]::Zero)
        Start-Sleep -Milliseconds 200
        [Trial.Keys]::keybd_event(0x20, 0, 2, [UIntPtr]::Zero)
        Start-Sleep -Seconds 2
        & $PSCommandPath -Step picture -Name "$Name-list"
        [Trial.Keys]::keybd_event(0x5B, 0, 2, [UIntPtr]::Zero)
    }
    'shell' {
        # What a sign-out and sign-in does to the programs that draw the language list: they start again.
        # Only for a throw-away test machine.
        foreach ($n in 'SystemSettings', 'TextInputHost', 'ShellExperienceHost', 'StartMenuExperienceHost', 'ctfmon', 'explorer') {
            $found = @(Get-Process $n -ErrorAction SilentlyContinue)
            "shell: $n running $($found.Count)"
            $found | Stop-Process -Force -ErrorAction SilentlyContinue
        }
        Start-Sleep -Seconds 5
        if (-not (Get-Process explorer -ErrorAction SilentlyContinue)) { Start-Process explorer.exe }
        if (-not (Get-Process ctfmon -ErrorAction SilentlyContinue)) { Start-Process ctfmon.exe }
        Start-Sleep -Seconds 20
        foreach ($n in 'TextInputHost', 'ctfmon', 'explorer') { "shell: $n running again $(@(Get-Process $n -ErrorAction SilentlyContinue).Count)" }
    }
    'show' {
        "show: languages [$((Get-ItemProperty 'HKCU:\Control Panel\International\User Profile').Languages -join ', ')]"
        foreach ($l in (Get-WinUserLanguageList)) {
            "show: entry tag [$($l.LanguageTag)] name [$($l.LocalizedName)] own [$($l.Autonym)] methods [$($l.InputMethodTips -join ', ')]"
        }
        Get-ChildItem 'HKCU:\Control Panel\International\User Profile' | ForEach-Object {
            $k = Get-ItemProperty $_.PSPath
            "show: profile [$($_.PSChildName)] cached [$($k.CachedLanguageName)] number [$($k.TransientLangId)]"
        }
    }
    'before' {
        # The Rohingya entry written to the list before Setup runs, holding the first of Windows' spare language
        # numbers, to see whether Setup's keyboard then joins it.
        $root = 'HKCU:\Control Panel\International\User Profile'
        $tag = $Tags[0]
        New-Item "$root\$tag" -Force | Out-Null
        Set-ItemProperty "$root\$tag" -Name TransientLangId -Value 0x2000 -Type DWord
        $langs = @((Get-ItemProperty $root).Languages) + $tag
        Set-ItemProperty $root -Name Languages -Value ([string[]]$langs) -Type MultiString
        "before: wrote entry [$tag] with number 0x2000"
    }
    'command' {
        # The keyboard that Setup registered, put under the Rohingya tag through Windows' own list command.
        $tip = (Get-WinUserLanguageList | ForEach-Object { $_.InputMethodTips } | Where-Object { $_ -like '*{*' } | Select-Object -First 1)
        "command: keyboard [$tip]"
        if (-not $tip) { break }
        $body = $tip.Substring($tip.IndexOf(':'))
        foreach ($tag in $Tags) {
            foreach ($number in '2000', '2400', '1000') {
                $list = New-WinUserLanguageList 'en-US'
                try {
                    $list.Add($tag)
                    $list[1].InputMethodTips.Clear()
                    $list[1].InputMethodTips.Add("$number$body")
                    Set-WinUserLanguageList $list -Force -WarningAction SilentlyContinue
                } catch { "command: $tag under $number refused: $($_.Exception.Message)"; continue }
                foreach ($l in (Get-WinUserLanguageList)) {
                    if ($l.LanguageTag -eq 'en-US') { continue }
                    "command: $tag under ${number}: entry tag [$($l.LanguageTag)] name [$($l.LocalizedName)] methods [$($l.InputMethodTips -join ', ')]"
                }
                if (@(Get-WinUserLanguageList).Count -lt 2) { "command: $tag under ${number}: dropped" }
                if (@(Get-WinUserLanguageList | Where-Object { $_.LanguageTag -like 'rhg*' }).Count) { return }
            }
        }
    }
    'control' {
        # Which kinds of language does the list keep when no keyboard is named? Languages Windows has data for but
        # no fixed number, languages it has no data for, and the Rohingya tags.
        foreach ($t in $Tags) {
            $new = $null
            try { $new = New-WinUserLanguageList $t } catch { "control ${t}: refused: $($_.Exception.Message)"; continue }
            $b = New-Object System.Text.StringBuilder 96
            $n = [Trial.Nls]::ResolveLocaleName($t, $b, 96)
            $offered = "name [$($new[0].LocalizedName)] methods [$($new[0].InputMethodTips -join ', ')] number 0x{0:X4} resolves to [{1}]" -f [Trial.Nls]::LocaleNameToLCID($t, 0), $b.ToString()
            $list = New-WinUserLanguageList 'en-US'
            $list.Add($t)
            Set-WinUserLanguageList $list -Force -WarningAction SilentlyContinue
            $got = @((Get-WinUserLanguageList) | Where-Object { $_.LanguageTag -ne 'en-US' })
            if ($got.Count) {
                $k = Get-ItemProperty "HKCU:\Control Panel\International\User Profile\$($got[0].LanguageTag)" -ErrorAction SilentlyContinue
                foreach ($e in (Get-WinUserLanguageList)) {
                    if ($e.LanguageTag -eq 'en-US') { continue }
                    $k = Get-ItemProperty "HKCU:\Control Panel\International\User Profile\$($e.LanguageTag)" -ErrorAction SilentlyContinue
                    "control ${t}: offered $offered; KEPT as [$($e.LanguageTag)] name [$($e.LocalizedName)] methods [$($e.InputMethodTips -join ', ')] number [$($k.TransientLangId)] cached [$($k.CachedLanguageName)]"
                }
            } else { "control ${t}: offered $offered; DROPPED" }
        }
        Set-WinUserLanguageList (New-WinUserLanguageList 'en-US') -Force -WarningAction SilentlyContinue
    }
    'define' {
        # A definition for one more tag (language and script, no region), named Rohingya, right to left.
        Add-Type -AssemblyName sysglobl
        foreach ($t in $Tags) {
            try {
                $b = New-Object Globalization.CultureAndRegionInfoBuilder $t, ([Globalization.CultureAndRegionModifiers]::Neutral)
                $b.LoadDataFromCultureInfo([Globalization.CultureInfo]::InvariantCulture)
                $b.CultureEnglishName = 'Rohingya'; $b.CultureNativeName = 'Rohingya'
                $b.ThreeLetterISOLanguageName = 'rhg'; $b.TwoLetterISOLanguageName = 'rhg'; $b.ThreeLetterWindowsLanguageName = 'RHG'
                $b.IsRightToLeft = $true
                $file = Join-Path $env:TEMP "$t.ldml"
                if (Test-Path $file) { Remove-Item $file }
                $b.Save($file)
                [IO.File]::WriteAllText($file, [IO.File]::ReadAllText($file).Replace('Invariant Language', 'Rohingya'))
                [Globalization.CultureAndRegionInfoBuilder]::CreateFromLdml($file).Register()
                "defined $t"
            } catch { "not defined ${t}: $($_.Exception.Message)" }
        }
    }
    'add' {
        $list = New-WinUserLanguageList 'en-US'
        $list.Add($Tags[0])
        Set-WinUserLanguageList $list -Force -WarningAction SilentlyContinue
        "add: asked for [$($Tags[0])]"
    }
    'picker' {
        [void][Windows.Globalization.Language, Windows.Globalization, ContentType = WindowsRuntime]
        foreach ($t in $Tags) {
            try { $l = New-Object Windows.Globalization.Language $t; $c = New-Object Globalization.CultureInfo $t }
            catch { "picker ${t}: $($_.Exception.Message)"; continue }
            "picker ${t}: name [$($l.DisplayName)] direction $($l.LayoutDirection); culture [$($c.DisplayName)] English [$($c.EnglishName)] right-to-left $($c.TextInfo.IsRightToLeft) number 0x$('{0:X4}' -f $c.LCID) reading layout $(LocaleText $t 0x70)"
        }
    }
    'replace' {
        # The tag is in the language list already, so Windows counts it as one of its own. Its definition is
        # replaced: same tag, named Rohingya, right to left.
        Add-Type -AssemblyName sysglobl
        foreach ($t in $Tags) {
            foreach ($kind in 'Neutral, Replacement', 'Replacement') {
                try {
                    $b = New-Object Globalization.CultureAndRegionInfoBuilder $t, ([Globalization.CultureAndRegionModifiers]$kind)
                    $b.LoadDataFromCultureInfo((New-Object Globalization.CultureInfo $t))
                    if ($kind -eq 'Replacement') { $b.LoadDataFromRegionInfo((New-Object Globalization.RegionInfo $t)) }
                    $b.CultureEnglishName = 'Rohingya'; $b.CultureNativeName = 'Rohingya'
                    $b.IsRightToLeft = $true
                    $file = Join-Path $env:TEMP "$t.ldml"
                    if (Test-Path $file) { Remove-Item $file }
                    $b.Save($file)
                    $text = [IO.File]::ReadAllText($file)
                    ([regex]::Matches($text, '<msLocale:(englishLanguage|nativeLanguage|englishDisplayName|nativeDisplayName|readingLayout|textInfoName|languageNameAbbr)[^<>]*>') | ForEach-Object { "definition line $($_.Value)" })
                    $text = [regex]::Replace($text, '(<msLocale:(?:englishLanguage|nativeLanguage) type=")[^"]*(")', '${1}Rohingya${2}')
                    [IO.File]::WriteAllText($file, $text)
                    [Globalization.CultureAndRegionInfoBuilder]::CreateFromLdml($file).Register()
                    "replaced $t as [$kind]"
                    break
                } catch { "not replaced $t as [$kind]: $($_.Exception.Message)" }
            }
        }
    }
    'region' {
        # A definition for the tag with a region, the form Windows resolves a lent language number to.
        Add-Type -AssemblyName sysglobl
        foreach ($t in $Tags) {
            foreach ($kind in 'None', 'Replacement') {
                try {
                    $b = New-Object Globalization.CultureAndRegionInfoBuilder $t, ([Globalization.CultureAndRegionModifiers]$kind)
                    $b.LoadDataFromCultureInfo([Globalization.CultureInfo]::InvariantCulture)
                    $b.LoadDataFromRegionInfo((New-Object Globalization.RegionInfo 'US'))
                    $b.CultureEnglishName = 'Rohingya'; $b.CultureNativeName = 'Rohingya'
                    $b.ThreeLetterISOLanguageName = 'rhg'; $b.TwoLetterISOLanguageName = 'rhg'; $b.ThreeLetterWindowsLanguageName = 'RHG'
                    $b.IsRightToLeft = $true
                    $file = Join-Path $env:TEMP "$t.ldml"
                    if (Test-Path $file) { Remove-Item $file }
                    $b.Save($file)
                    $text = [IO.File]::ReadAllText($file).Replace('Invariant Language', 'Rohingya')
                    $text = [regex]::Replace($text, '(<msLocale:(?:englishLanguage|nativeLanguage) type=")[^"]*(")', '${1}Rohingya${2}')
                    [IO.File]::WriteAllText($file, $text)
                    [Globalization.CultureAndRegionInfoBuilder]::CreateFromLdml($file).Register()
                    "defined $t as [$kind]"
                    break
                } catch { "not defined $t as [${kind}]: $($_.Exception.Message)" }
            }
        }
    }
    'append' {
        # The way Setup would do it: the tag is added to the list the person already has.
        $list = Get-WinUserLanguageList
        if (-not ($list | Where-Object { $_.LanguageTag -eq $Tags[0] })) { $list.Add($Tags[0]) }
        Set-WinUserLanguageList $list -Force -WarningAction SilentlyContinue
        "append: asked for [$($Tags[0])]"
    }
    'drop' {
        $list = Get-WinUserLanguageList
        $entry = $list | Where-Object { $_.LanguageTag -eq $Tags[0] } | Select-Object -First 1
        if ($entry) { [void]$list.Remove($entry) }
        Set-WinUserLanguageList $list -Force -WarningAction SilentlyContinue
        "drop: [$($Tags[0])] found $([bool]$entry)"
    }
    'tipoff' {
        # Our keyboard, and the plain layout Windows puts beside it, off the spare language numbers.
        Add-Type -Namespace Trial -Name Input -MemberDefinition '[DllImport("input.dll", CharSet = CharSet.Unicode)] public static extern bool InstallLayoutOrTip(string id, uint flags);'
        foreach ($l in (Get-WinUserLanguageList)) {
            foreach ($m in @($l.InputMethodTips)) {
                if ($m -match '^(2000|2400|2800|2C00):' -and ($Name -eq 'screen' -or $m.StartsWith($Name)) -and ($m -like '*B9D4760F*' -or $m -match ':0000')) {
                    "tipoff: $m from [$($l.LanguageTag)]: $([Trial.Input]::InstallLayoutOrTip($m, 1))"
                }
            }
        }
    }
    'tipon' {
        # Our keyboard under the number Windows gave the tag.
        Add-Type -Namespace Trial -Name Input -MemberDefinition '[DllImport("input.dll", CharSet = CharSet.Unicode)] public static extern bool InstallLayoutOrTip(string id, uint flags);'
        $number = (Get-ItemProperty "HKCU:\Control Panel\International\User Profile\$($Tags[0])" -ErrorAction SilentlyContinue).TransientLangId
        if (-not $number) { "tipon: [$($Tags[0])] has no number"; break }
        $id = '{0:X4}:{{B9D4760F-4C07-44E5-86C5-54B783A942D2}}{{0BF6E755-2B23-405A-9AD0-885B6636A4AB}}' -f $number
        "tipon: $id $([Trial.Input]::InstallLayoutOrTip($id, 0))"
        Start-Sleep -Seconds 2
        $plain = '{0:X4}:00000409' -f $number
        "tipon: plain layout off $plain $([Trial.Input]::InstallLayoutOrTip($plain, 1))"
    }
}
