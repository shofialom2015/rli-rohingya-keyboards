# Trial: does Windows show a language by a name of our own once a custom locale is registered for its tag?
# Runs on a throw-away test machine only. Windows PowerShell 5.1, administrator.
#   language-name-trial.ps1 -Step read      prints what Windows says about the tags
#   language-name-trial.ps1 -Step register  registers the custom locales
#   language-name-trial.ps1 -Step list      adds the tag to the user's language list and prints the list
param([ValidateSet('read', 'register', 'list')][string]$Step = 'read')

$tags = 'rhg', 'rhg-Rohg', 'rhg-Rohg-MM', 'qaa-Latn'

Add-Type -Namespace Trial -Name Nls -MemberDefinition @'
[DllImport("kernel32.dll", CharSet = CharSet.Unicode)]
public static extern int GetLocaleInfoEx(string name, uint type, System.Text.StringBuilder data, int size);
[DllImport("kernel32.dll", CharSet = CharSet.Unicode)]
public static extern int LocaleNameToLCID(string name, uint flags);
[DllImport("kernel32.dll", CharSet = CharSet.Unicode)]
public static extern bool IsValidLocaleName(string name);
'@

function LocaleText([string]$tag, [uint32]$type) {
    $b = New-Object System.Text.StringBuilder 256
    if ([Trial.Nls]::GetLocaleInfoEx($tag, $type, $b, 256) -gt 0) { $b.ToString() } else { '(none)' }
}

function Read-Tags {
    [void][Windows.Globalization.Language, Windows.Globalization, ContentType = WindowsRuntime]
    foreach ($t in $tags) {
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
                $b.Register()
                "registered $($p.Tag)"
            } catch {
                "not registered $($p.Tag): $($_.Exception.Message)"
            }
        }
        Get-ChildItem "$env:windir\Globalization" -Filter *.nlp -ErrorAction SilentlyContinue | ForEach-Object { "file $($_.Name) $($_.Length) bytes" }
    }
    'list' {
        foreach ($t in 'rhg-Rohg-MM', 'rhg-Rohg', 'rhg') {
            $list = Get-WinUserLanguageList
            $before = $list.Count
            try { $list.Add($t) } catch { "add ${t} refused: $($_.Exception.Message)"; continue }
            Set-WinUserLanguageList $list -Force -WarningAction SilentlyContinue
            $after = Get-WinUserLanguageList
            "added ${t}: list had $before, has $($after.Count)"
        }
        foreach ($l in Get-WinUserLanguageList) {
            "entry tag [$($l.LanguageTag)] English [$($l.EnglishName)] own [$($l.Autonym)] name [$($l.LocalizedName)] methods [$($l.InputMethodTips -join ', ')]"
        }
        Get-ItemProperty 'HKCU:\Control Panel\International\User Profile\*' -ErrorAction SilentlyContinue | ForEach-Object {
            "profile [$($_.PSChildName)] cached [$($_.CachedLanguageName)] number [$($_.TransientLangId)]"
        }
        Read-Tags
    }
}
