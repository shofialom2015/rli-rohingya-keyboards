# Another right-to-left language already in Windows' language list before Setup runs (a finding of 1 Jan 2027: with
# Arabic added first, Windows+Space went English, Arabic and the Rohingya keyboard never came on in Notepad).
# Counted: the keyboard is listed, comes on with Windows+Space, and types. If it does not come on, two possible causes
# are tried in turn and reported: a fresh program (Notepad started again), and the language list written again.
param([string]$Setup, [string]$First = 'ar-SA')
$ErrorActionPreference = 'Stop'
function Say([string]$s) { Write-Host $s }
Add-Type -ReferencedAssemblies System.Windows.Forms -TypeDefinition @'
using System; using System.Runtime.InteropServices;
public static class K8 {
  [StructLayout(LayoutKind.Sequential)] struct KI { public ushort vk, scan; public uint flags, time; public IntPtr extra; }
  [StructLayout(LayoutKind.Explicit, Size = 40)] struct INPUT { [FieldOffset(0)] public uint type; [FieldOffset(8)] public KI ki; }
  [DllImport("user32.dll")] static extern uint SendInput(uint n, INPUT[] a, int size);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowTextW(IntPtr h, System.Text.StringBuilder s, int n);
  public static string Front() { var h = GetForegroundWindow(); var t = new System.Text.StringBuilder(300); GetWindowTextW(h, t, 300); uint pid; GetWindowThreadProcessId(h, out pid); return "[" + t + "] process " + pid; }
  [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr h, int how);
  [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] static extern IntPtr GetKeyboardLayout(uint thread);
  static void One(ushort vk, bool up) { var a = new INPUT[1]; a[0].type = 1; a[0].ki.vk = vk; a[0].ki.flags = (up ? 2u : 0u) | ((vk == 0x5B || vk == 0x23) ? 1u : 0u); SendInput(1, a, 40); }
  public static void Down(ushort vk) { One(vk, false); }
  public static void Up(ushort vk) { One(vk, true); }
  public static void Chord(ushort[] held, ushort vk) { foreach (var m in held) One(m, false); One(vk, false); System.Threading.Thread.Sleep(30); One(vk, true); for (int i = held.Length - 1; i >= 0; i--) One(held[i], true); }
  public static bool ToFront(IntPtr h) { One(0x12, false); One(0x12, true); ShowWindow(h, 9); SetForegroundWindow(h); System.Threading.Thread.Sleep(500); return GetForegroundWindow() == h; }
  public static string Hkl() { uint pid; return GetKeyboardLayout(GetWindowThreadProcessId(GetForegroundWindow(), out pid)).ToInt64().ToString("X8"); }
}
'@
Add-Type -TypeDefinition @'
using System; using System.Runtime.InteropServices;
[StructLayout(LayoutKind.Sequential)] public struct TfProfile { public uint type; public ushort langid; public Guid clsid; public Guid profile; public Guid catid; public IntPtr hklSub; public uint caps; public IntPtr hkl; public uint flags; }
[ComImport, Guid("71C6E74D-0F28-11D8-A82A-00065B84435C"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
public interface IEnumTfProfiles { void Clone(out IntPtr e); [PreserveSig] int Next(uint n, [Out, MarshalAs(UnmanagedType.LPArray)] TfProfile[] p, out uint got); void Reset(); void Skip(uint n); }
[ComImport, Guid("71C6E74C-0F28-11D8-A82A-00065B84435C"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
public interface ITfProfileMgr {
  [PreserveSig] int ActivateProfile(uint type, ushort langid, ref Guid clsid, ref Guid profile, IntPtr hkl, uint flags);
  void DeactivateProfile(); void GetProfile(); [PreserveSig] int EnumProfiles(ushort langid, out IEnumTfProfiles e);
}
[ComImport, Guid("1F02B6C5-7842-4EE6-8A0B-9A24183A95CA"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
public interface ITfProfiles {
  void Register(); void Unregister(); void AddLanguageProfile(); void RemoveLanguageProfile(); void EnumInputProcessorInfo();
  void GetDefaultLanguageProfile(); void SetDefaultLanguageProfile(); void ActivateLanguageProfile(); void GetActiveLanguageProfile();
  void GetLanguageProfileDescription(); void GetCurrentLanguage(); void ChangeCurrentLanguage(); void GetLanguageList(); void EnumLanguageProfiles();
  [PreserveSig] int EnableLanguageProfile(ref Guid clsid, ushort langid, ref Guid profile, int enable);
  [PreserveSig] int IsEnabledLanguageProfile(ref Guid clsid, ushort langid, ref Guid profile, out int enabled);
}
public static class Tf {
  static readonly Guid Cls = new Guid("33C53A50-F456-4884-B049-85FD643ECFED");
  public static Guid Tip = new Guid("B9D4760F-4C07-44E5-86C5-54B783A942D2"), Prof = new Guid("0BF6E755-2B23-405A-9AD0-885B6636A4AB");
  static object Make() { return Activator.CreateInstance(Type.GetTypeFromCLSID(Cls)); }
  public static string List() {
    var m = (ITfProfileMgr)Make(); IEnumTfProfiles e; if (m.EnumProfiles(0, out e) != 0 || e == null) return "(no list)";
    var sb = new System.Text.StringBuilder(); var a = new TfProfile[1]; uint got;
    while (e.Next(1, a, out got) == 0 && got == 1) {
      if (a[0].type == 1 && a[0].clsid != Tip) continue;   // text services other than ours are left out
      sb.AppendFormat("{0}{1:X4} {2} flags {3}; ", a[0].type == 1 ? "tip " : "layout ", a[0].langid, a[0].type == 1 ? "ours" : a[0].hkl.ToInt64().ToString("X8"), a[0].flags);
    }
    return sb.ToString();
  }
  public static string Enabled(ushort lang) { var p = (ITfProfiles)Make(); int on; int hr = p.IsEnabledLanguageProfile(ref Tip, lang, ref Prof, out on); return hr == 0 ? (on != 0 ? "enabled" : "NOT enabled") : ("hr 0x" + hr.ToString("X8")); }
  public static int Enable(ushort lang) { var p = (ITfProfiles)Make(); return p.EnableLanguageProfile(ref Tip, lang, ref Prof, 1); }
  [DllImport("input.dll", CharSet = CharSet.Unicode)] public static extern bool InstallLayoutOrTip(string list, uint flags);
}
'@
function TfView($label) { Say "TSF $label | $([Tf]::List()) | ours under 0x2000: $([Tf]::Enabled(0x2000))" }
function Key([uint16]$vk, $ms = 200) { [K8]::Chord(@(), $vk); Start-Sleep -Milliseconds $ms }
function Held([uint16]$m, [uint16]$vk, $ms = 200) { [K8]::Chord(@($m), $vk); Start-Sleep -Milliseconds $ms }
function CodePoints([string]$t) { $o = @(); for ($i = 0; $i -lt $t.Length; $i++) { $c = [char]::ConvertToUtf32($t, $i); if ($c -gt 0xFFFF) { $i++ }; $o += ('{0:X4}' -f $c) }; $o -join ' ' }
function Lists {
  Say "   language list: $((Get-WinUserLanguageList | ForEach-Object { $_.LanguageTag + ' [' + ($_.InputMethodTips -join ',') + ']' }) -join ' ; ')"
  foreach ($k in Get-ChildItem 'HKCU:\Control Panel\International\User Profile') {
    $p = Get-ItemProperty $k.PSPath; $tips = @($p.PSObject.Properties.Name | Where-Object { $_ -match '^[0-9A-Fa-f]{4}:' })
    Say ("   user profile {0}: TransientLangId {1} | {2}" -f $k.PSChildName, $(if ($p.TransientLangId) { '0x{0:X4}' -f $p.TransientLangId } else { '-' }), ($tips -join ', '))
  }
  $pre = Get-ItemProperty 'HKCU:\Keyboard Layout\Preload' -ErrorAction SilentlyContinue
  if ($pre) { Say "   preload: $((@($pre.PSObject.Properties | Where-Object { $_.Name -match '^\d+$' } | ForEach-Object { $_.Name + '=' + $_.Value })) -join ', ')" }
  foreach ($root in 'HKCU', 'HKLM') {
    $key = "${root}:\Software\Microsoft\CTF\TIP\{B9D4760F-4C07-44E5-86C5-54B783A942D2}\LanguageProfile"
    if (Test-Path $key) { foreach ($lp in Get-ChildItem $key -Recurse) { $v = Get-ItemProperty $lp.PSPath; Say ("   {0} profile {1}: Enable {2}" -f $root, ($lp.Name -replace '^.*LanguageProfile\\', ''), $v.Enable) } }
    else { Say "   $root has no profile key" }
  }
}
$note = $null
# Windows 11's Notepad is a packaged program: the started process hands over to another one, so the window is looked for
# by the program's name.
function NoteStart {
  # A fresh Windows 11 test machine shows a "Microsoft account" window of its own that stays in front of every program
  # (see ab-probe.ps1). It belongs to the test machine, not to the keyboard, and is ended; a search window is closed.
  foreach ($try in 1..3) {
    if ([K8]::Front() -notmatch '^\[Microsoft account\] process (\d+)') { break }
    Say "test machine | in front: $([K8]::Front()); it is ended"; Stop-Process -Id ([int]$Matches[1]) -Force -ErrorAction SilentlyContinue; Start-Sleep -Seconds 4
  }
  if ([K8]::Front() -match '^\[Search\]') { [K8]::Chord(@(), 0x1B); Start-Sleep -Seconds 1 }
  Get-Process notepad -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue; Start-Sleep -Seconds 1; Start-Process notepad
  foreach ($i in 1..40) { Start-Sleep -Milliseconds 500; $script:note = Get-Process notepad -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne 0 } | Select-Object -First 1; if ($script:note) { Start-Sleep -Seconds 3; return } }
  throw 'Notepad showed no window'
}
function NoteFront { $h = (Get-Process -Id $script:note.Id).MainWindowHandle; foreach ($i in 1..5) { if ([K8]::ToFront([IntPtr]$h)) { return }; Start-Sleep -Seconds 1 }; throw "Notepad is not in front, but $([K8]::Front())" }
function NoteRead { [System.Windows.Forms.Clipboard]::Clear(); Held 0x11 0x41; Held 0x11 0x43 400; $t = [string][System.Windows.Forms.Clipboard]::GetText(); Key 0x23 100; CodePoints $t }
function NoteClear { NoteFront; Held 0x11 0x41 150; Key 0x08 200 }
function Which { NoteClear; Key 0x4B; $g = NoteRead; NoteClear; $h = [K8]::Hkl(); if ($g -eq '10D11') { "rohingya" } elseif ($g -match '^00[46]B$') { "english" } elseif ($g -eq '') { "nothing ($h)" } else { "other $g ($h)" } }
function Round($label) {
  NoteFront
  $seen = @()
  foreach ($i in 1..6) { $k = Which; if ($seen.Count -and $k -eq $seen[0]) { break }; $seen += $k; [K8]::Chord(@(0x5B), 0x20); Start-Sleep -Milliseconds 1500 }
  Say "ROUND $label | Windows+Space goes: $($seen -join ', ')"
  return ($seen -contains 'rohingya')
}

if ($First -ne 'none') {
  $list = Get-WinUserLanguageList
  $list.Add($First)
  Set-WinUserLanguageList $list -Force -WarningAction SilentlyContinue
  Start-Sleep -Seconds 5
}
Say "FIRST | $First added before Setup"
Lists
$p = Start-Process (Resolve-Path $Setup).Path -ArgumentList '/S' -PassThru -Wait
Say "keyboard Setup: exit $($p.ExitCode)"
Start-Sleep -Seconds 5
Lists
TfView 'after Setup'
Get-Content (Join-Path $env:ProgramData 'RLI Rohingya Phonetic\setup.log') -ErrorAction SilentlyContinue | Select-Object -Last 25 | ForEach-Object { Say "   setup.log | $_" }
NoteStart
$ok = Round 'after Setup'
function Reach($label, [scriptblock]$press) {
  NoteFront; $seen = @(Which)
  foreach ($n in 1..4) { & $press $n; Start-Sleep -Milliseconds 1500; $seen += Which }
  Say "WAYS $label | $($seen -join ', ')"
  return ($seen -contains 'rohingya')
}
$held = Reach 'Windows held, Space pressed 1, 2, 3, 4 times (from where the last left off)' { param($n) [K8]::Down(0x5B); foreach ($i in 1..$n) { [K8]::Down(0x20); Start-Sleep -Milliseconds 80; [K8]::Up(0x20); Start-Sleep -Milliseconds 350 }; [K8]::Up(0x5B) }
$alt = Reach 'left Alt+Shift, once each time' { param($n) [K8]::Down(0xA4); [K8]::Down(0xA0); Start-Sleep -Milliseconds 80; [K8]::Up(0xA0); [K8]::Up(0xA4) }
Say "WAYS SUM | quick Windows+Space: $(if ($ok) { 'reaches' } else { 'never reaches' }) | Windows held: $(if ($held) { 'reaches' } else { 'never reaches' }) | Alt+Shift: $(if ($alt) { 'reaches' } else { 'never reaches' }) the Rohingya keyboard"
$ok = $ok -or $held -or $alt
if ($ok) {
  # types two words with the keyboard: Notepad must hold no mark (the PowerPoint mark is PowerPoint's only)
  $round = $null
  NoteClear
  foreach ($i in 1..6) { if ((Which) -eq 'rohingya') { break }; [K8]::Chord(@(0x5B), 0x20); Start-Sleep -Milliseconds 1500 }
  NoteClear; foreach ($c in 'kitab salam '.ToCharArray()) { Key ([uint16][char]([string]$c).ToUpper()) 170 }
  Say "TYPED | Notepad holds [$(NoteRead)]"
} else {
  # remedies, one after the other, each with a fresh Notepad: the first one after which the keyboard comes on is named
  $fixes = [ordered]@{
    'moved to second place in the list, then added again' = {
      $l = Get-WinUserLanguageList; $r = $l | Where-Object { $_.LanguageTag -like 'rhg*' } | Select-Object -First 1
      if ($r) { [void]$l.Remove($r); $l.Insert(1, $r); Set-WinUserLanguageList $l -Force -WarningAction SilentlyContinue; Start-Sleep -Seconds 3 }
      Say "   InstallLayoutOrTip after the move: $([Tf]::InstallLayoutOrTip('2000:{B9D4760F-4C07-44E5-86C5-54B783A942D2}{0BF6E755-2B23-405A-9AD0-885B6636A4AB}', 0))"
      Lists
    }
    'enabled for this person in the text framework' = { Say "   EnableLanguageProfile: 0x$('{0:X8}' -f [Tf]::Enable(0x2000))" }
    'added again with InstallLayoutOrTip'           = { Say "   InstallLayoutOrTip: $([Tf]::InstallLayoutOrTip('2000:{B9D4760F-4C07-44E5-86C5-54B783A942D2}{0BF6E755-2B23-405A-9AD0-885B6636A4AB}', 0))" }
    'text input program started again'              = { Get-Process ctfmon, TextInputHost -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue; Start-Sleep -Seconds 2; Start-Process (Join-Path $env:SystemRoot 'System32\ctfmon.exe'); Start-Sleep -Seconds 4 }
  }
  $worked = 'none'
  foreach ($f in $fixes.Keys) {
    try { & $fixes[$f] } catch { Say "   $f | failed: $($_.Exception.Message)" }
    Start-Sleep -Seconds 3
    TfView "after: $f"
    NoteStart
    if (Round "after: $f") { $worked = $f; break }
  }
  Lists
  Say "CAUSE | the keyboard came on after: $worked"
}
Say "RESULT FIRST $First | keyboard $(if ($ok) { 'comes on' } else { 'does NOT come on' }) after Setup"
try { Stop-Process -Id $note.Id -Force } catch {}

if (-not $ok) { exit 1 }
