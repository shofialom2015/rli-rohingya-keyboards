# Where does Word put its cursor when Rohingya is typed after English? One line is typed with real key presses and the
# line is photographed at every step, once for each way Windows can describe the keyboard's language.
param([string]$Setup, [string]$Tests = (Split-Path $PSScriptRoot), [ValidateSet('start', 'control', 'scripts', 'other-defined', 'own-defined', 'other-added', 'own-added', 'same-scripts', 'other-scripts', 'person', 'person-rohg', 'person-together', 'person-parent', 'system-parent', 'system-together', 'system-rohg-together')][string]$Phase = 'start')
$ErrorActionPreference = 'Stop'
# the key presser and the Word installer are those of word-trials.ps1
$whole = [IO.File]::ReadAllText((Join-Path $Tests 'word-trials.ps1')) -replace "`r`n", "`n"
$Pictures = 'word-pictures'
$head = $whole.Substring($whole.IndexOf('function Say('), $whole.IndexOf("`nif (`$Setup) {") - $whole.IndexOf('function Say('))
. ([scriptblock]::Create($head))
$probe = [IO.File]::ReadAllText((Join-Path $PSScriptRoot 'language-probe.ps1')) -replace "`r`n", "`n"
$from = $probe.IndexOf("'ask-language.ps1'`n@'`n") + "'ask-language.ps1'`n@'`n".Length
$askFile = Join-Path $env:TEMP 'ask-language.ps1'
Set-Content $askFile $probe.Substring($from, $probe.IndexOf("`n'@ | Set-Content `$askFile") - $from) -Encoding UTF8
$ps = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
$define = Join-Path $PSScriptRoot 'define-region.ps1'
$ErrorActionPreference = 'Continue'
function Ask($label) { $tag = if ($script:askTag) { $script:askTag } else { 'rhg-Zzzz' }; & $ps -NoProfile -ExecutionPolicy Bypass -File $askFile -Label $label -Tag $tag -Region "$tag-001" | Where-Object { $_ -match 'number 0x|Languages:|Globalization' -and $_ -notmatch 'en-US: number' } | ForEach-Object { Say $_ } }
$tip = '2000:{B9D4760F-4C07-44E5-86C5-54B783A942D2}{0BF6E755-2B23-405A-9AD0-885B6636A4AB}'
function Set-List($tag, $keyboard) {
  $c = "`$l = New-WinUserLanguageList en-US; "
  if ($tag) { $c += "`$l.Add('$tag'); "; if ($keyboard) { $c += "`$l[1].InputMethodTips.Clear(); `$l[1].InputMethodTips.Add('$keyboard'); " } }
  & $ps -NoProfile -Command ($c + "Set-WinUserLanguageList `$l -Force -WarningAction SilentlyContinue"); Start-Sleep -Seconds 4
  Say "LIST | $((& $ps -NoProfile -Command "(Get-WinUserLanguageList | ForEach-Object { `$_.LanguageTag + ' [' + (`$_.InputMethodTips -join ',') + ']' }) -join ' ; '"))"
}
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System; using System.Drawing; using System.Drawing.Imaging;
// five frames in 0.7 s, the darkest of each point kept, so a cursor that blinks is always in the picture
public static class Line { public static string Shot(int x, int y, int w, int h) { using (var b = new Bitmap(w, h)) { using (var g = Graphics.FromImage(b)) g.CopyFromScreen(x, y, 0, 0, b.Size);
  for (int n = 0; n < 4; n++) { System.Threading.Thread.Sleep(170); using (var c = new Bitmap(w, h)) { using (var g = Graphics.FromImage(c)) g.CopyFromScreen(x, y, 0, 0, c.Size); for (int i = 0; i < w; i++) for (int j = 0; j < h; j++) { var q = c.GetPixel(i, j); if (q.GetBrightness() < b.GetPixel(i, j).GetBrightness()) b.SetPixel(i, j, q); } } } using (var m = new System.IO.MemoryStream()) { b.Save(m, ImageFormat.Png); return Convert.ToBase64String(m.ToArray()); } } } }
'@
function K([string]$t) { foreach ($c in $t.ToCharArray()) { [Keys6]::Chord(@(), [uint16]$(if ($c -eq ' ') { 0x20 } else { [int][char]([string]$c).ToUpper() })); Start-Sleep -Milliseconds 190 } }
function Front { [void][Keys6]::ToFront([IntPtr]$x.ActiveWindow.Hwnd) }
function Look($way, $step) {
  Start-Sleep -Milliseconds 700
  $codes = @($doc.Content.Text.TrimEnd([char]13).ToCharArray() | ForEach-Object { '{0:X4}' -f [int]$_ }) -join ' '
  $word = '?'; try { $word = '0x{0:X4}' -f [int]$x.Keyboard() } catch { $word = $_.Exception.Message }
  $places = @(foreach ($ch in $doc.Content.Characters) { $l = 0; $t = 0; $w = 0; $h = 0; try { $x.ActiveWindow.GetPoint([ref]$l, [ref]$t, [ref]$w, [ref]$h, $ch); "$l+$w" } catch { '-' } }) -join ' '
  Say "CURSOR | $way | $step | language Windows gives the window 0x$('{0:X4}' -f [Keys6]::Language()), Word says $word | text [$codes] | letters at $places | paragraph direction $($doc.Paragraphs.Item(1).ReadingOrder)"
  if (-not $script:box) { $l = 0; $t = 0; $w = 0; $h = 0; $x.ActiveWindow.GetPoint([ref]$l, [ref]$t, [ref]$w, [ref]$h, $doc.Content.Characters.Item(1)); $script:box = @([Math]::Max(0, $l - 30), [Math]::Max(0, $t - 12), 420, ($h + 24)) }
  Say "PICTURE $way-$step begins"; Say ([Line]::Shot($script:box[0], $script:box[1], $script:box[2], $script:box[3])); Say "PICTURE $way-$step ends"
}
function Type-In($way) {
  Ask $way
  $script:x = New-Object -ComObject Word.Application; $x.Visible = $true; $x.DisplayAlerts = 0; $script:box = $null
  Start-Sleep -Seconds 8
  $id = [uint32](Get-Process WINWORD)[0].Id
  $script:doc = $null
  foreach ($i in 1..6) { try { $script:doc = $x.Documents.Add() } catch {}; if ($doc) { break }; Say "Word not ready ($i): $([Keys6]::WindowsOf($id))"; [void][Keys6]::CloseDialogs($id); Start-Sleep -Seconds 4 }
  Start-Sleep -Seconds 3
  foreach ($i in 1..5) { $closed = [Keys6]::CloseDialogs($id); if (-not $closed) { break }; Say "dialog of Word closed: $closed"; Start-Sleep -Seconds 3 }
  $x.WindowState = 1; $x.ActiveWindow.View.Zoom.Percentage = 150; Front; Start-Sleep -Seconds 1
  K 'hello '; Front; if ($doc.Content.Text.Length -lt 6) { Start-Sleep -Seconds 3; Front; K 'hello ' }
  Look $way '1-english'
  [Keys6]::Chord(@(0x5B), 0x20); Start-Sleep -Milliseconds 2000; Front; Look $way '2-keyboard-on'
  K 'kit'; Look $way '3-three-letters'
  K 'ab'; Look $way '4-word'
  K ' '; Look $way '5-word-and-space'
  [Keys6]::Chord(@(0x5B), 0x20); Start-Sleep -Milliseconds 2000; Front; Look $way '6-english-again'
  if ($script:more) {
    [Keys6]::Chord(@(0x5B), 0x20); Start-Sleep -Milliseconds 2000; Front; $x.Selection.RtlRun(); Look $way '7-rtl-run-command'
    K 'kit'; Look $way '8-three-more'; $x.Selection.RtlRun(); Look $way '9-rtl-run-again'
  }
  $doc.Saved = $true; $doc.Close([ref]0); $x.Quit(); Start-Sleep -Seconds 2
  Get-Process WINWORD -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep -Seconds 1
}
New-Item 'HKCU:\Software\Microsoft\Office\16.0\Common\General' -Force | Out-Null
Set-ItemProperty 'HKCU:\Software\Microsoft\Office\16.0\Common\General' ShownFirstRunOptin 1 -Type DWord
if ($Phase -eq 'start') { $p = Start-Process (Resolve-Path $Setup).Path -ArgumentList '/S' -PassThru -Wait; Say "keyboard Setup: exit $($p.ExitCode)"; Start-Sleep -Seconds 12 }
Say "PHASE | $Phase | $(Get-Date -Format HH:mm:ss)"
# First run (2 Jan 2027): N'Ko, with the same lent number 0x2000, gets its cursor right in Word, as Arabic does. With Rohingya's
# keyboard on, Windows gave Word's window the number 0x0409 (English) until the keyboard's profile named a layout under it.
$profileKey = 'HKLM:\SOFTWARE\Microsoft\CTF\TIP\{B9D4760F-4C07-44E5-86C5-54B783A942D2}\LanguageProfile\0x00002000\{0BF6E755-2B23-405A-9AD0-885B6636A4AB}'
Add-Type -TypeDefinition @"
using System; using System.Runtime.InteropServices;
public static class Hold { [DllImport("user32.dll")] static extern void keybd_event(byte vk, byte scan, uint flags, UIntPtr extra);
  public static void Down(byte vk) { keybd_event(vk, 0, (vk == 0x5B) ? 1u : 0u, UIntPtr.Zero); } public static void Up(byte vk) { keybd_event(vk, 0, ((vk == 0x5B) ? 1u : 0u) | 2u, UIntPtr.Zero); } }
"@
# the list that Windows key + Space opens, twice round, so the keyboard ends where it was
function Flyout($way) {
  [Hold]::Down(0x5B); Start-Sleep -Milliseconds 200; [Hold]::Down(0x20); [Hold]::Up(0x20); Start-Sleep -Milliseconds 1500
  Say "PICTURE flyout-$way begins"; Say ([Keys6]::ShotText()); Say "PICTURE flyout-$way ends"
  [Hold]::Down(0x20); [Hold]::Up(0x20); Start-Sleep -Milliseconds 400; [Hold]::Up(0x5B); Start-Sleep -Seconds 1
}
function Remake-List { Set-List '' ''; Get-Process ctfmon -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep -Seconds 2; Start-Process ctfmon.exe; Start-Sleep -Seconds 2; Set-List 'rhg-Zzzz' $tip }
function Run-Define { & $ps -NoProfile -ExecutionPolicy Bypass -File $define @args | ForEach-Object { Say $_ } }
# Fourth run: under rhg-Adlm Word's cursor is right, under rhg-Phnx not, so Office keeps its own list of right-to-left script codes.
# Does that list hold Rohingya's own code, Rohg? Windows' list command drops rhg-Rohg, so on this test machine the person's list is
# written by hand, the way Windows writes a language it has no permanent number for.
$up = 'HKCU:\Control Panel\International\User Profile'
function Hand-Rohg {
  Set-List 'rhg-Zzzz' $tip
  $old = Get-Item "$up\rhg-Zzzz"
  New-Item "$up\rhg-Rohg" -Force | Out-Null
  foreach ($n in $old.GetValueNames()) { New-ItemProperty "$up\rhg-Rohg" -Name $n -Value $old.GetValue($n) -PropertyType $old.GetValueKind($n) -Force | Out-Null }
  Set-ItemProperty "$up\rhg-Rohg" CachedLanguageName 'Rohingya'
  Remove-Item "$up\rhg-Zzzz" -Recurse -Force
  New-ItemProperty $up -Name Languages -PropertyType MultiString -Value @('en-US', 'rhg-Rohg') -Force | Out-Null
  Get-Process ctfmon -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep -Seconds 2; Start-Process ctfmon.exe; Start-Sleep -Seconds 3
  Say "LIST | by hand, read back by Windows: $((& $ps -NoProfile -Command "(Get-WinUserLanguageList | ForEach-Object { `$_.LanguageTag + ' [' + (`$_.InputMethodTips -join ',') + ']' }) -join ' ; '")) | written: $((Get-ItemProperty $up).Languages -join ', ')"
}
function Settings-Page($name) {
  Get-Process SystemSettings -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue; Start-Sleep -Seconds 1
  Start-Process 'ms-settings:regionlanguage'; Start-Sleep -Seconds 12
  Say "PICTURE flyout-settings-$name begins"; Say ([Keys6]::ShotText()); Say "PICTURE flyout-settings-$name ends"
  Get-Process SystemSettings -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
  Say "LIST | after the Settings page: $((Get-ItemProperty $up).Languages -join ', ')"
}
function Crashes($when) { $e = @(Get-WinEvent -FilterHashtable @{ LogName = 'Application'; ProviderName = 'Application Error'; StartTime = $script:began } -ErrorAction SilentlyContinue); Say "CRASHES | $when | $($e.Count): $(($e | ForEach-Object { ($_.Message -split "`n")[0..1] -join ' ' }) -join ' ; ') | explorer running since $((Get-Process explorer -ErrorAction SilentlyContinue | ForEach-Object StartTime) -join ', ')" }
function As-System([string]$more) {
  $log = Join-Path $env:PUBLIC 'define-log.txt'; Remove-Item $log -ErrorAction SilentlyContinue
  $act = New-ScheduledTaskAction -Execute $ps -Argument "-NoProfile -ExecutionPolicy Bypass -Command `"& '$define' $more *> '$log'`""
  Register-ScheduledTask -TaskName 'OwnLanguageTest' -Action $act -User 'SYSTEM' -RunLevel Highest -Force | Out-Null
  Start-ScheduledTask -TaskName 'OwnLanguageTest'
  foreach ($i in 1..30) { Start-Sleep -Seconds 1; if ((Get-ScheduledTask -TaskName 'OwnLanguageTest').State -eq 'Ready' -and (Test-Path $log)) { break } }
  Unregister-ScheduledTask -TaskName 'OwnLanguageTest' -Confirm:$false
  Get-Content $log -ErrorAction SilentlyContinue | ForEach-Object { Say "AS SYSTEM | $_" }
}
function Fresh($tag) { Set-List '' ''; Get-Process ctfmon -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep -Seconds 2; Start-Process ctfmon.exe; Start-Sleep -Seconds 2; foreach ($n in 'rhg-Zzzz-001', 'rhg-Zzzz', 'rhg-Adlm-001', 'rhg-Adlm') { if ((Get-Item 'HKLM:\SYSTEM\CurrentControlSet\Control\Nls\CustomLocale' -ErrorAction SilentlyContinue).GetValue($n)) { Run-Define -Out -Name $n } }; $script:askTag = $tag; Set-List $tag $tip }
# Sixth run. Windows' own definitions carry two things ours lacked: a language-level definition names its region-level locale
# (specificCultureName), and every locale says which scripts it is written in. Does Word go by those scripts, or by the locale's name?
# Each way has a machine of its own and a time limit, and the script says the time at each act.
function Defined($n) { [bool](Get-Item 'HKLM:\SYSTEM\CurrentControlSet\Control\Nls\CustomLocale' -ErrorAction SilentlyContinue).GetValue($n) }
function Link($language, $to = 'rhg-Adlm-001', $more = '') {
  if (-not (Defined $to)) { Say "LINK | $Phase | not made: the region level is not defined"; exit 1 }
  Act 'link'; As-System "-Name $language -Kind Neutral -Specific $to $more"
}
function Act($what) { Say "ACT | $Phase | $what | $(Get-Date -Format HH:mm:ss)" }
$script:began = Get-Date
Get-Process WINWORD -ErrorAction SilentlyContinue | Stop-Process -Force
switch ($Phase) {
  'start' { Set-ItemProperty $profileKey SubstituteLayout '0x04092000'; Set-List '' ''; Run-Define -Out -Name 'rhg-Zzzz' }
  # today's language, with a region level and no word about scripts: what the others are compared with
  'control' { Fresh 'rhg-Zzzz'; Run-Define -Name 'rhg-Zzzz-001' }
  # the same, and the region level says it is written in a right-to-left script Office knows
  'scripts' { Fresh 'rhg-Zzzz'; Run-Define -Name 'rhg-Zzzz-001' -Scripts 'Adlm' }
  # the language level (plain name) names a region level, which is defined FIRST: without it Word, Explorer and the search box
  # crashed (run 53347060077). "other": the language in the person's list stays rhg-Zzzz. "own": it is rhg-Adlm.
  'other-defined' { Fresh 'rhg-Adlm'; Run-Define -Name 'rhg-Adlm-001'; Set-List 'rhg-Zzzz' $tip; $script:askTag = 'rhg-Zzzz'; Link 'rhg-Zzzz' }
  'own-defined' { Fresh 'rhg-Adlm'; Run-Define -Name 'rhg-Adlm-001'; Link 'rhg-Adlm' }
  # the same two, with the region level made by Windows' own system account as an addition, which needs no language in any list
  'other-added' { Fresh 'rhg-Zzzz'; As-System '-Name rhg-Adlm-001 -Kind None'; Link 'rhg-Zzzz' }
  # can the language stay rhg-Zzzz altogether, when both its levels say they are written in a right-to-left script Office knows?
  'same-scripts' { Fresh 'rhg-Zzzz'; As-System '-Name rhg-Zzzz-001 -Kind None -Scripts Adlm'; Link 'rhg-Zzzz' 'rhg-Zzzz-001' '-Scripts Adlm' }
  'other-scripts' { Fresh 'rhg-Zzzz'; As-System '-Name rhg-Adlm-001 -Kind None'; Link 'rhg-Zzzz' 'rhg-Adlm-001' '-Scripts Adlm' }
  # same-scripts passed. Made by the person who has the language in their list (as Setup does today) instead of by the system account?
  # And does all of it come off again? -rohg: the scripts are Rohingya's own first. -together: both levels taken out by one program.
  # -parent: the region level does not name ours as its parent, so the language level can go first.
  { $_ -like 'person*' } { Fresh 'rhg-Zzzz'; $sc = $(if ($Phase -eq 'person-rohg') { 'Rohg;Adlm' } else { 'Adlm' }); $pa = $(if ($Phase -eq 'person-parent') { 'rhg' } else { 'rhg-Zzzz' })
    Run-Define -Name 'rhg-Zzzz-001' -Scripts $sc -Parent $pa
    if (Defined 'rhg-Zzzz-001') { Run-Define -Name 'rhg-Zzzz' -Kind 'Neutral, Replacement' -Specific 'rhg-Zzzz-001' -Scripts $sc } }
  'system-parent' { Fresh 'rhg-Zzzz'; As-System '-Name rhg-Zzzz-001 -Kind None -Scripts Adlm -Parent rhg'; Link 'rhg-Zzzz' 'rhg-Zzzz-001' '-Scripts Adlm' }
  # Only the system account's definitions keep the lent number (run 53352724422), and only one program may take both out.
  { $_ -like 'system-*together' } { Fresh 'rhg-Zzzz'; $sc = $(if ($Phase -like '*rohg*') { "-Scripts 'Rohg;Adlm'" } else { '-Scripts Adlm' })
    As-System "-Name rhg-Zzzz-001 -Kind None $sc"; Link 'rhg-Zzzz' 'rhg-Zzzz-001' $sc }
  'own-added' { Fresh 'rhg-Adlm'; As-System '-Name rhg-Adlm-001 -Kind None'; Link 'rhg-Adlm' }
}
if ($Phase -ne 'start') {
  Act 'switch list'; Flyout $Phase; Act 'type'; Type-In $Phase; Crashes $Phase
  Act 'Settings'; Settings-Page $Phase; Crashes "$Phase, after Settings"
  Set-List '' ''; $order = $(if ($Phase -like '*-parent') { 'rhg-Zzzz', 'rhg-Zzzz-001' } elseif ($Phase -like '*-together') { , 'rhg-Zzzz-001+rhg-Zzzz' } else { 'rhg-Zzzz-001', 'rhg-Zzzz' })
  foreach ($n in $order) { foreach ($round in 1..3) { Run-Define -Out -Name $n; if (-not (Defined (($n -split '\+')[-1]))) { break }; Start-Sleep -Seconds 3 } }
  Start-Sleep -Seconds 5; Crashes "$Phase, after everything was taken out"; Say "LEFT | $Phase | $(((Get-Item 'HKLM:\SYSTEM\CurrentControlSet\Control\Nls\CustomLocale').GetValueNames()) -join ', ')"
}
Act 'clear'
Say 'WORD CURSOR | done'
exit 0
