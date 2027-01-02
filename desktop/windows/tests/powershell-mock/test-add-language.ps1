param([string]$Script, [string]$Case, [string]$Mode = '')
class Lang { [string]$LanguageTag; $InputMethodTips = [System.Collections.Generic.List[string]]::new()
  Lang([string]$t) { $this.LanguageTag = $t } }
class LList : System.Collections.Generic.List[object] {
  [void] Add([object]$o) { if ($o -is [string]) { ([System.Collections.Generic.List[object]]$this).Add([Lang]::new($o)) } else { ([System.Collections.Generic.List[object]]$this).Add($o) } } }
$C='{B9D4760F-4C07-44E5-86C5-54B783A942D2}{0BF6E755-2B23-405A-9AD0-885B6636A4AB}'
$global:W = @{ langs = @(); profile = @{}; hklm = @{}; hkcu = @{}; reg = @(); calls = @() }
function NewL($tag, $tips) { $l = [Lang]::new($tag); foreach ($t in $tips) { $l.InputMethodTips.Add($t) }; $l }
$W.langs = @( (NewL 'en-US' @('0409:00000409')) )
if ($Case -eq 'onen') { $W.langs = @( (NewL 'en-US' @('0409:00000409',"0409:$C")) ); $W.reg = @(0x0409) }
if ($Case -eq 'stray') { $W.langs += (NewL 'qaa-Latn' @("2000:$C")); $W.profile['qaa-Latn'] = 0x2000; $W.reg = @(0x2000) }
if ($Case -eq 'old24') { $W.langs += (NewL 'rhg-Rohg' @("2400:$C")); $W.profile['rhg-Rohg'] = 0x2400; $W.reg = @(0x2400) }
if ($Case -eq 'second') { $W.profile['de-XX'] = 0x2000; $W.profile['xx-YY']=0x2400; $W.langs += (NewL 'de-XX' @('2000:00000407')); $W.langs += (NewL 'xx-YY' @('2400:00000407')) }
if ($Mode -eq 'user-norereg') { $W.reg = @(0x2000,0x2400,0x2800,0x2C00,0x0409) }
if ($Mode -eq 'user-done') { $W.hkcu['LanguageReady'] = 2 }
if ($Case -eq 'mixed') { $W.langs += (NewL 'rhg-Rohg' @("2000:$C",'2000:00002000')); $W.profile['rhg-Rohg'] = 0x2000; $W.langs += (NewL 'ur-PK' @('0420:00000420')); $W.reg = @(0x2000) }
if ($Case -eq 'had203') { $W.hkcu['override'] = '2000:{B9D4760F-4C07-44E5-86C5-54B783A942D2}{0BF6E755-2B23-405A-9AD0-885B6636A4AB}' }
function global:Get-WinUserLanguageList { $l = [LList]::new(); foreach ($x in $W.langs) { $c = NewL $x.LanguageTag $x.InputMethodTips; $l.Add($c) }; ,$l }
function global:Set-WinUserLanguageList($list, [switch]$Force) {
  $W.calls += 'set'; $new = @()
  foreach ($x in $list) {
    if ($x.InputMethodTips.Count -eq 0 -and -not ($W.langs | ? LanguageTag -eq $x.LanguageTag)) {
      $used = $W.profile.Values; $id = @(0x2000,0x2400,0x2800,0x2C00) | ? { $used -notcontains $_ } | select -First 1
      $W.profile[$x.LanguageTag] = $id; $x.InputMethodTips.Add(('{0:X4}:{0:X8}' -f $id))
    }
    # Windows drops a keyboard that is not registered for that number
    foreach ($t in @($x.InputMethodTips)) { if ($t -like "*B9D4760F*") { $id = [Convert]::ToInt32($t.Substring(0,4),16); if ($W.reg -notcontains $id) { [void]$x.InputMethodTips.Remove($t) } } }
    if ($x.InputMethodTips.Count -eq 0 -and $W.profile.ContainsKey($x.LanguageTag)) { $x.InputMethodTips.Add(('{0:X4}:{0:X8}' -f $W.profile[$x.LanguageTag])) }
    $new += (NewL $x.LanguageTag $x.InputMethodTips)
  }
  if ($Case -eq 'noen') { foreach ($y in $new) { if ($y.LanguageTag -eq 'en-US') { foreach ($t in @($y.InputMethodTips)) { if ($t -like '*B9D4760F*') { [void]$y.InputMethodTips.Remove($t) } } } } }
  if ($Case -eq 'norhg') { $new = @($new | ? { $_.LanguageTag -notlike 'rhg*' }) }
  foreach ($k in @($W.profile.Keys)) { if (-not ($new | ? LanguageTag -eq $k)) { $W.profile.Remove($k) } }
  $W.langs = $new }
function global:Start-Process($FilePath, $ArgumentList, [switch]$Wait, [switch]$PassThru, $WindowStyle) {
  if ($ArgumentList -contains '/u') { $W.reg = @() } else { $W.reg = @(0x2000,0x2400,0x2800,0x2C00,0x0409) + @($W.hklm.Values) }
  $W.calls += "regsvr32 $ArgumentList"; [pscustomobject]@{ ExitCode = 0 } }
function global:Start-Sleep { }
function global:Set-WinDefaultInputMethodOverride($InputTip) { $W.hkcu["override"] = $InputTip }
function global:Get-WinDefaultInputMethodOverride { if ($W.hkcu["override"]) { [pscustomobject]@{ InputMethodTip = $W.hkcu["override"] } } }
function global:Remove-ItemProperty($Path, $Name) { $W.hkcu.Remove("override") }
function global:Test-Path($p) { if ($p -like '*User Profile*') { $t = ($p -split "[\\/]")[-1]; return ($t -eq 'User Profile') -or $W.profile.ContainsKey($t) }; return $true }
function global:Get-ItemProperty($p) { if ($p -like 'HKCU:\Software*') { return [pscustomobject]@{ LanguageReady = $W.hkcu['LanguageReady'] } }; $t = ($p -split "[\\/]")[-1]; [pscustomobject]@{ TransientLangId = $W.profile[$t] } }
function global:Get-ChildItem($p) { foreach ($k in $W.profile.Keys) { [pscustomobject]@{ PSPath = "User Profile\$k"; PSChildName = $k } } }
function global:New-Item { }
function global:New-ItemProperty($Path, $Name, $PropertyType, $Value, [switch]$Force) { if ($Path -like 'HKCU:*') { $W.hkcu[$Name] = $Value } else { $W.hklm[$Path] = $Value } }
$env:SystemRoot = '/tmp/pstest/win'; $env:TEMP = '/tmp/pstest'
Remove-Item /tmp/pstest/RLIRohingyaPhonetic-setup.log -ErrorAction SilentlyContinue
if ($Mode -like 'user*') { & $Script -Dir '/tmp/x' -User } elseif ($Mode -eq 'remove') { & $Script -Dir '/tmp/x' -Remove } else { & $Script -Dir '/tmp/x' }
"exit=$LASTEXITCODE  ready=$($W.hkcu["LanguageReady"]) override=$($W.hkcu["override"])  registered=" + (($W.reg | % { '0x{0:X4}' -f $_ }) -join ',')
foreach ($l in $W.langs) { "{0}: {1}" -f $l.LanguageTag, ($l.InputMethodTips -join ',') }
"calls: " + ($W.calls -join ' | ')
