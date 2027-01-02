# One comparison in every kind of text box: the same two words are (A) typed with the Rohingya keyboard, key by key,
# and (B) put in as the identical characters with the keyboard off (pasted). After each, the program is asked what it
# stored and where it drew every letter, and a picture of the box is printed into the log. Where B is wrong as well,
# the program draws Rohingya wrongly by itself; where only A is wrong, the keyboard is the cause.
# -Only search: the two search boxes of Windows. -Only boxes: the text boxes of programs and the web page.
# -Only boxes32: the text boxes of a 32-bit program.
param([string]$Setup, [string]$Doc = '', [string]$Only = '')
$shell = 'powershell'; $is32 = $Only -eq 'boxes32'
if ($is32) { $Only = 'boxes'; $shell = Join-Path $env:WINDIR 'SysWOW64\WindowsPowerShell\v1.0\powershell.exe' }
$ErrorActionPreference = 'Stop'
function Say([string]$s) { Write-Host $s }
New-Item -ItemType Directory -Force (Join-Path $env:LOCALAPPDATA 'RLI Rohingya Phonetic') | Out-Null; Set-Content (Join-Path $env:LOCALAPPDATA 'RLI Rohingya Phonetic\trace-on') 'on'   # a recorder build notes counts there, never text
Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes, System.Windows.Forms, System.Drawing
Add-Type -ReferencedAssemblies System.Drawing, System.Windows.Forms -TypeDefinition @'
using System; using System.Drawing; using System.Drawing.Imaging; using System.Runtime.InteropServices; using System.Text;
public static class AB {
  [StructLayout(LayoutKind.Sequential)] struct KI { public ushort vk, scan; public uint flags, time; public IntPtr extra; }
  [StructLayout(LayoutKind.Explicit, Size = 40)] struct INPUT { [FieldOffset(0)] public uint type; [FieldOffset(8)] public KI ki; }
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int l, t, r, b; }
  [DllImport("user32.dll")] static extern uint SendInput(uint n, INPUT[] a, int size);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] static extern bool BringWindowToTop(IntPtr h);
  [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr h, int how);
  [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] static extern void mouse_event(uint f, uint x, uint y, uint d, UIntPtr e);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowTextW(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassNameW(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] static extern bool AttachThreadInput(uint a, uint b, bool on);
  [DllImport("kernel32.dll")] static extern uint GetCurrentThreadId();
  static void One(ushort vk, bool up) { var a = new INPUT[1]; a[0].type = 1; a[0].ki.vk = vk; a[0].ki.flags = (up ? 2u : 0u) | ((vk == 0x5B || vk == 0xA5 || (vk >= 0x21 && vk <= 0x28) || vk == 0x2E) ? 1u : 0u); SendInput(1, a, 40); }
  public static void Chord(ushort[] held, ushort vk) { foreach (var m in held) One(m, false); One(vk, false); System.Threading.Thread.Sleep(30); One(vk, true); for (int i = held.Length - 1; i >= 0; i--) One(held[i], true); }
  public static string Front() { IntPtr h = GetForegroundWindow(); var t = new StringBuilder(600); var c = new StringBuilder(100); GetWindowTextW(h, t, 600); GetClassNameW(h, c, 100); uint pid; GetWindowThreadProcessId(h, out pid); return "class [" + c + "] title [" + t + "] process " + pid; }
  public static string Title(IntPtr h) { var t = new StringBuilder(4000); GetWindowTextW(h, t, 4000); return t.ToString(); }
  public static bool ToFront(IntPtr h) {
    if (GetForegroundWindow() == h) return true;
    uint pid; uint theirs = GetWindowThreadProcessId(GetForegroundWindow(), out pid), mine = GetCurrentThreadId();
    One(0x12, false); One(0x12, true);
    if (theirs != 0 && theirs != mine) AttachThreadInput(mine, theirs, true);
    ShowWindow(h, 9); BringWindowToTop(h); SetForegroundWindow(h);
    if (theirs != 0 && theirs != mine) AttachThreadInput(mine, theirs, false);
    System.Threading.Thread.Sleep(500);
    return GetForegroundWindow() == h;
  }
  public static void Click(int dx, int dy) { RECT r; GetWindowRect(GetForegroundWindow(), out r); SetCursorPos(r.l + dx, r.t + dy); System.Threading.Thread.Sleep(80); mouse_event(2, 0, 0, 0, UIntPtr.Zero); mouse_event(4, 0, 0, 0, UIntPtr.Zero); }
  // the window in front (at most w by h from its top left corner) as a JPEG in base64
  public static string Shot(int w, int h) {
    RECT r; GetWindowRect(GetForegroundWindow(), out r);
    var s = System.Windows.Forms.Screen.PrimaryScreen.Bounds;
    int x = Math.Max(r.l, s.X), y = Math.Max(r.t, s.Y); w = Math.Min(w, Math.Min(r.r, s.Right) - x); h = Math.Min(h, Math.Min(r.b, s.Bottom) - y);
    if (w < 10 || h < 10) { x = s.X; y = s.Y; w = Math.Min(1200, s.Width); h = Math.Min(700, s.Height); }
    using (var bmp = new Bitmap(w, h)) { using (var g = Graphics.FromImage(bmp)) g.CopyFromScreen(x, y, 0, 0, new Size(w, h));
      var enc = Array.Find(ImageCodecInfo.GetImageEncoders(), e => e.MimeType == "image/jpeg"); var p = new EncoderParameters(1); p.Param[0] = new EncoderParameter(System.Drawing.Imaging.Encoder.Quality, 70L);
      using (var m = new System.IO.MemoryStream()) { bmp.Save(m, enc, p); return Convert.ToBase64String(m.ToArray()); } }
  }
}
'@
function Pic($name, $w = 1100, $h = 420) { Say "PICTURE $name begins"; Say ([AB]::Shot($w, $h)); Say "PICTURE $name ends" }
function Hex([string]$t) { $o = @(); for ($i = 0; $i -lt $t.Length; $i++) { if ([char]::IsHighSurrogate($t[$i]) -and $i + 1 -lt $t.Length) { $o += '{0:X}' -f [char]::ConvertToUtf32($t, $i); $i++ } else { $o += '{0:X4}' -f [int]$t[$i] } }; $o -join ' ' }
function Chord($held, $vk, $ms = 250) { [AB]::Chord([uint16[]]$held, [uint16]$vk); Start-Sleep -Milliseconds $ms }
function Keys([string]$t, $ms = 170) { foreach ($c in $t.ToCharArray()) { $v = if ($c -eq ' ') { 0x20 } else { [int][char]([string]$c).ToUpper() }; [AB]::Chord([uint16[]]@(), [uint16]$v); Start-Sleep -Milliseconds $ms } }
function Toggle { [AB]::Chord([uint16[]]@(0x5B), [uint16]0x20); Start-Sleep -Milliseconds 1500 }
$want = -join @(0x10D11, 0x10D1E, 0x10D03, 0x10D1D, 0x10D01, 0x10D22, 0x20, 0x10D0F, 0x10D1D, 0x10D13, 0x10D1D, 0x10D14 | ForEach-Object { [char]::ConvertFromUtf32($_) })
Say "the two words, as the keyboard's design gives them for the keys 'kitab salam': $(Hex $want)"
Say "Windows $([Environment]::OSVersion.Version) $env:PROCESSOR_ARCHITECTURE"

if ($Setup) {
  $p = Start-Process (Resolve-Path $Setup).Path -ArgumentList '/S' -PassThru -Wait
  Say "Setup exit $($p.ExitCode)"; Start-Sleep -Seconds 8
}

# One target: $focus puts the cursor in the empty box, $read gives "stored|details", $clear empties the box.
# A: the keyboard is switched on (checked by what one key gives), the keys are typed, the keyboard is switched off.
# B: the same characters from the clipboard with Ctrl+V.
$script:rows = @()
function Probe($name, [scriptblock]$focus, [scriptblock]$read, [scriptblock]$clear, [string]$keys = 'kitab salam', [scriptblock]$afterB = $null) {
  try {
    & $focus; Start-Sleep -Milliseconds 600
    # B first, in the box as the program made it: the keyboard is off (checked by what one key gives)
    $isOff = $false
    foreach ($try in 1..3) {
      Keys 'k'; Start-Sleep -Milliseconds 500; $got = [string](& $read); & $clear; Start-Sleep -Milliseconds 400
      if ($got -notmatch '10D11') { $isOff = $true; break }
      Toggle
    }
    if (-not $isOff) { throw "the keyboard could not be switched off (one key gave [$got])" }
    if ($got -notmatch '006B') { Say "AB $name | note: with the keyboard off the key k gave [$got]" }
    [System.Windows.Forms.Clipboard]::SetText($want); Start-Sleep -Milliseconds 300
    Chord @(0x11) 0x56 900
    $b = [string](& $read); Say "AB $name | B same characters pasted, keyboard off | $b"; Pic "$name-B-pasted"
    if ($afterB) { & $afterB }
    & $clear; Start-Sleep -Milliseconds 400
    # A: the keyboard on, key by key
    $on = $false
    foreach ($try in 1..3) {
      Toggle
      Keys 'k'; Start-Sleep -Milliseconds 500; $got = [string](& $read); & $clear; Start-Sleep -Milliseconds 400
      if ($got -match '10D11') { $on = $true; break }
    }
    if (-not $on) { Say "AB $name | A NOT MADE: the keyboard did not come on in this box (one key gave [$got]) | in front: $([AB]::Front())"; Pic "$name-A-not-made"; $script:rows += "$name | A not made | B $(($b -split '\|')[0].Trim())"; return }
    Keys $keys; Start-Sleep -Milliseconds 900
    $a = [string](& $read); Say "AB $name | A typed with the keyboard | $a"; Pic "$name-A-typed"
    # C: the keyboard switched off again, two English letters typed after the Rohingya words
    Toggle; Keys ' ab'; Start-Sleep -Milliseconds 700
    Say "AB $name | C English typed after it, keyboard off | $([string](& $read))"; Pic "$name-C-English-after"
    & $clear
    $sa = ($a -split '\|')[0].Trim(); $sb = ($b -split '\|')[0].Trim()
    $script:rows += "$name | A stored $(if ($sa -eq (Hex $want)) { 'as designed' } else { 'DIFFERENT' }) | B stored $(if ($sb -eq (Hex $want)) { 'as pasted' } else { 'DIFFERENT' }) | A and B stored the same: $($sa -eq $sb) | A and B details the same: $((($a -split '\|', 2)[1]) -eq (($b -split '\|', 2)[1]))"
  } catch { Say "AB $name | NOT MADE: $($_.Exception.Message) | in front: $([AB]::Front())"; $script:rows += "$name | not made: $($_.Exception.Message)" }
}
function SelectAllDelete { Chord @(0x11) 0x41 200; Chord @() 0x2E 300 }

# A fresh Windows 11 test machine shows a "Microsoft account" window of its own that stays in front of every program
# (measured 1 Jan 2027). It belongs to the test machine, not to the keyboard: the program showing it is named and ended.
foreach ($try in 1..3) {
  $front = [AB]::Front()
  if ($front -notmatch 'title \[Microsoft account\] process (\d+)') { break }
  $owner = Get-Process -Id ([int]$Matches[1]) -ErrorAction SilentlyContinue
  Say "AB test machine | a window of Windows is in front: $front, program $($owner.ProcessName); it is ended"
  if ($owner) { Stop-Process -Id $owner.Id -Force -ErrorAction SilentlyContinue }
  Start-Sleep -Seconds 4
}
foreach ($try in 1..2) { if ([AB]::Front() -match 'title \[Search\]') { Say 'AB test machine | the search window of Windows is open in front; it is closed with Escape'; Chord @() 0x1B 1200 } }
Say "AB test machine | in front before the boxes: $([AB]::Front())"
if ($Only -ne 'search') {
# ---- 1 and 2: a classic Windows text box (class Edit) and a formatted one (RichEdit), in a small program of their own.
# The program itself reports its text, the place of every character and the font in use, into a file, when asked.
$work = Join-Path $env:TEMP 'ab-probe'; New-Item -ItemType Directory -Force $work | Out-Null
$hostScript = Join-Path $work 'boxes.ps1'
Set-Content $hostScript -Encoding UTF8 @'
param($work)
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type -TypeDefinition 'using System; using System.Runtime.InteropServices; public static class W { [DllImport("user32.dll")] public static extern IntPtr SendMessageW(IntPtr h, uint m, IntPtr w, IntPtr l); [DllImport("user32.dll")] public static extern int GetWindowLongW(IntPtr h, int i); [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetClassNameW(IntPtr h, System.Text.StringBuilder s, int n); public static string Class(IntPtr h) { var s = new System.Text.StringBuilder(128); GetClassNameW(h, s, 128); return s.ToString(); } }'
$f = New-Object Windows.Forms.Form; $f.Text = 'AB boxes'; $f.Width = 900; $f.Height = 500; $f.StartPosition = 'Manual'; $f.Left = 40; $f.Top = 40; $f.TopMost = $true
$e = New-Object Windows.Forms.TextBox; $e.Left = 20; $e.Top = 20; $e.Width = 840; $e.Font = New-Object Drawing.Font('Segoe UI', 24)
$r = New-Object Windows.Forms.RichTextBox; $r.Left = 20; $r.Top = 110; $r.Width = 840; $r.Height = 120; $r.Font = New-Object Drawing.Font('Segoe UI', 24)
$p1 = New-Object Windows.Forms.TextBox; $p1.Left = 20; $p1.Top = 245; $p1.Width = 400; $p1.Font = New-Object Drawing.Font('Segoe UI', 18); $p1.UseSystemPasswordChar = $true
$p2 = New-Object Windows.Forms.TextBox; $p2.Left = 20; $p2.Top = 305; $p2.Width = 400; $p2.Font = New-Object Drawing.Font('Segoe UI', 18); $p2.PasswordChar = [char]'*'
# the newer kind of formatted box (RICHEDIT50W), which a .NET program of this age makes only when asked
Add-Type -ReferencedAssemblies System.Windows.Forms -TypeDefinition 'using System; using System.Runtime.InteropServices; using System.Windows.Forms; public class Rich50 : RichTextBox { [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] static extern IntPtr LoadLibraryW(string n); protected override CreateParams CreateParams { get { var c = base.CreateParams; if (LoadLibraryW("msftedit.dll") != IntPtr.Zero) c.ClassName = "RICHEDIT50W"; return c; } } }'
function NewRich { $b = New-Object Rich50; $b.Left = 20; $b.Top = 365; $b.Width = 840; $b.Height = 80; $b.Font = New-Object Drawing.Font('Segoe UI', 20); $f.Controls.Add($b); $b }
$n = NewRich
 $f.Controls.Add($e); $f.Controls.Add($r); $f.Controls.Add($p1); $f.Controls.Add($p2)
function Hex([string]$t) { $o = @(); for ($i = 0; $i -lt $t.Length; $i++) { if ([char]::IsHighSurrogate($t[$i]) -and $i + 1 -lt $t.Length) { $o += '{0:X}' -f [char]::ConvertToUtf32($t, $i); $i++ } else { $o += '{0:X4}' -f [int]$t[$i] } }; $o -join ' ' }
$t = New-Object Windows.Forms.Timer; $t.Interval = 150
$t.add_Tick({
  $ask = Join-Path $work 'ask.txt'
  if (-not (Test-Path $ask)) { return }
  $what = (Get-Content $ask -Raw).Trim(); Remove-Item $ask -Force
  $out = ''
  switch -Regex ($what) {
    '^focus edit' { $f.Activate(); $e.Focus(); $out = 'ok' }
    '^focus rich' { $f.Activate(); $r.Focus(); $out = 'ok' }
    '^rtl rich' { $r.RightToLeft = [Windows.Forms.RightToLeft]::Yes; $r.SelectAll(); $r.SelectionFont = New-Object Drawing.Font('RLI Sans', 24); $r.Select($r.TextLength, 0); $out = 'ok' }
    '^arabic rich' { $r.RightToLeft = [Windows.Forms.RightToLeft]::No; $r.Clear(); $r.Text = [string][char]0x0633 + [char]0x0644 + [char]0x0627 + [char]0x0645 + ' ' + [char]0x0643 + [char]0x062A + [char]0x0627 + [char]0x0628; $r.Select($r.TextLength, 0); $out = 'ok' }
    '^ltr rich' { $r.RightToLeft = [Windows.Forms.RightToLeft]::No; $out = 'ok' }
    '^font rich' { $r.SelectAll(); $r.SelectionFont = New-Object Drawing.Font('RLI Sans', 24); $r.Select($r.TextLength, 0); $out = 'ok' }
    '^clear' { $e.Clear(); $r.Clear(); $p1.Clear(); $p2.Clear(); $out = 'ok' }
    '^window' { $out = [string]$f.Handle.ToInt64() }
    '^bits' { $out = "$([IntPtr]::Size * 8)-bit, keyboard file in it: $(@([Diagnostics.Process]::GetCurrentProcess().Modules | Where-Object { $_.ModuleName -match '^RLIRohingya' } | ForEach-Object ModuleName) -join ', ')" }
    '^focus new' { $f.Activate(); $n.Focus(); $out = 'ok' }
    '^clear new' { $f.Controls.Remove($script:n); $script:n.Dispose(); $script:n = NewRich; $out = 'ok' }   # a box that has met nothing yet
    '^arabic new' { $n.Text = (-join [char[]](0x0643, 0x062A, 0x0627, 0x0628)) + " ab`n"; $n.Select($n.TextLength, 0); $n.ClearUndo(); $n.Modified = $false; $out = 'ok' }
    '^read new' {
      $xs = @(); $txt = $n.Text; for ($i = 0; $i -lt $txt.Length; $i++) { if (-not [char]::IsLowSurrogate($txt[$i])) { $xs += $n.GetPositionFromCharIndex($i).X } }
      $out = "$(Hex $txt) | $($xs -join ' ') | changed $($n.Modified), something to undo $($n.CanUndo) | $([W]::Class($n.Handle))"
    }
    '^focus pw1' { $f.Activate(); $p1.Focus(); $out = 'ok' }
    '^focus pw2' { $f.Activate(); $p2.Focus(); $out = 'ok' }
    '^read pw1' { $out = Hex $p1.Text }
    '^read pw2' { $out = Hex $p2.Text }
    '^read edit' {
      $xs = @(); for ($i = 0; $i -lt $e.Text.Length; $i++) { if (-not [char]::IsLowSurrogate($e.Text[$i])) { $xs += $e.GetPositionFromCharIndex($i).X } }
      $hf = [W]::SendMessageW($e.Handle, 0x31, [IntPtr]::Zero, [IntPtr]::Zero); $fn = if ($hf -ne [IntPtr]::Zero) { [Drawing.Font]::FromHfont($hf).Name } else { 'system font' }
      $out = "$(Hex $e.Text) | x of each character: $($xs -join ' ') | font of the box: $fn | right-to-left reading set on the box: $((([long][W]::GetWindowLongW($e.Handle, -20)) -band 0x2000) -ne 0) | window class $([W]::Class($e.Handle))"
    }
    '^read rich' {
      $xs = @(); $fonts = @(); $txt = $r.Text; $keepS = $r.SelectionStart; $keepL = $r.SelectionLength
      for ($i = 0; $i -lt $txt.Length; $i++) { if ([char]::IsLowSurrogate($txt[$i])) { continue }; $xs += $r.GetPositionFromCharIndex($i).X; $r.Select($i, $(if ([char]::IsHighSurrogate($txt[$i])) { 2 } else { 1 })); $fonts += $(if ($r.SelectionFont) { $r.SelectionFont.Name } else { 'mixed' }) }
      $r.Select($keepS, $keepL)
      $out = "$(Hex $txt) | x of each character: $($xs -join ' ') | font of each character: $(($fonts | Group-Object | ForEach-Object { "$($_.Name) x$($_.Count)" }) -join ', ') | window class $([W]::Class($r.Handle))"
    }
  }
  Set-Content (Join-Path $work 'answer.txt') $out -Encoding UTF8
})
$t.Start()
[Windows.Forms.Application]::Run($f)
'@
Remove-Item (Join-Path $work 'ask.txt'), (Join-Path $work 'answer.txt') -ErrorAction SilentlyContinue
$boxes = Start-Process $shell -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $hostScript, $work -PassThru
Start-Sleep -Seconds 5
function Ask($what) {
  Remove-Item (Join-Path $work 'answer.txt') -ErrorAction SilentlyContinue
  Set-Content (Join-Path $work 'ask.txt') $what
  foreach ($i in 1..40) { Start-Sleep -Milliseconds 150; if (Test-Path (Join-Path $work 'answer.txt')) { Start-Sleep -Milliseconds 80; return [string](Get-Content (Join-Path $work 'answer.txt') -Raw -Encoding UTF8).Trim() } }
  throw 'the box program did not answer'
}
# Password boxes: with the keyboard ON (shown by a Rohingya letter in the plain box beside it) the five keys of
# "kitab" are pressed in the password box. The keyboard must stay out: the box must hold the five English letters.
$script:pwGood = 0; $script:pwTotal = 0; $script:pwNotMade = 0
function PwTrial($name, [scriptblock]$focusPw, [scriptblock]$readPw, [scriptblock]$focusPlain, [scriptblock]$readPlain, [scriptblock]$clearAll, $rounds = 10) {
  $good = 0
  foreach ($r in 1..$rounds) {
    $script:pwTotal++
    try {
      & $clearAll; $on = $false
      foreach ($try in 1..3) { & $focusPlain; Start-Sleep -Milliseconds 300; Keys 'k'; Start-Sleep -Milliseconds 400; if ((([string](& $readPlain)) -split '\|')[0] -match '10D11') { $on = $true; break }; & $clearAll; Toggle }
      if (-not $on) { throw 'the keyboard could not be switched on in the plain box' }
      & $focusPw; Start-Sleep -Milliseconds 400; Keys 'kitab'; Start-Sleep -Milliseconds 500
      $got = (([string](& $readPw)) -split '\|')[0].Trim()
      & $focusPlain; Start-Sleep -Milliseconds 300; Keys 'k'; Start-Sleep -Milliseconds 400; $after = (([string](& $readPlain)) -split '\|')[0].Trim()
      $ok = $got -eq '006B 0069 0074 0061 0062'
      if ($ok) { $good++; $script:pwGood++ }
      Say "RESULT PASSWORD $name run $r | $(if ($ok) { 'PASS' } else { 'FAIL' }) | the password box holds [$got] | plain box beside it after the trial [$after]"
      if ($r -eq 1) { Pic "password-$name" }
    } catch { $script:pwNotMade++; Say "RESULT PASSWORD $name run $r | NOT MADE | $($_.Exception.Message) | in front: $([AB]::Front())" }
  }
  Say "RESULT SUM PASSWORD $name | $good of $rounds right"
  & $clearAll; & $focusPlain; Keys 'k'; Start-Sleep -Milliseconds 400; if ((([string](& $readPlain)) -split '\|')[0] -match '10D11') { Toggle }; & $clearAll
}
# The program names its window itself: Windows may call its console, in a Terminal window, its main window.
$boxWindow = [IntPtr][long](Ask 'window')
function BoxFront { if (-not [AB]::ToFront($boxWindow)) { throw "the box window is not in front: $([AB]::Front())" } }
Probe 'classic text box (Edit)' { BoxFront; [void](Ask 'focus edit') } { Ask 'read edit' } { [void](Ask 'clear'); [void](Ask 'focus edit') }
Probe 'formatted text box (RichEdit)' { BoxFront; [void](Ask 'focus rich') } { Ask 'read rich' } { [void](Ask 'clear'); [void](Ask 'focus rich') } 'kitab salam' { [void](Ask 'font rich'); Start-Sleep -Milliseconds 600; Say "AB formatted text box (RichEdit) | B2 the pasted text given RLI Sans by the program itself | $(Ask 'read rich')"; Pic 'formatted text box (RichEdit)-B2-program-font'
  [void](Ask 'rtl rich'); Start-Sleep -Milliseconds 700; Say "AB formatted text box (RichEdit) | B3 the same text, RLI Sans and the box set right to left by the program itself | $(Ask 'read rich')"; Pic 'formatted text box (RichEdit)-B3-program-font-and-right-to-left'
  [void](Ask 'arabic rich'); Start-Sleep -Milliseconds 700; Say "AB formatted text box (RichEdit) | B4 two Arabic words put in by the program, box left to right | $(Ask 'read rich')"; Pic 'formatted text box (RichEdit)-B4-Arabic'
  [void](Ask 'ltr rich'); Start-Sleep -Milliseconds 400 }
$tf = Join-Path $env:LOCALAPPDATA 'RLI Rohingya Phonetic\trace.txt'
Say "AB record of the keyboard for the older formatted box | $(if (Test-Path $tf) { @(Get-Content $tf | Where-Object { $_ -match ' read5 ' } | ForEach-Object { ($_ -split ' ', 2)[1] }) -join '; ' } else { 'no record file' })"
# The newer formatted box, typed: the places of the letters as the box reports them (the first character of a line is left
# out: the box reports the line's edge for it), the stored text, and every state on the way back with Ctrl+Z.
function NewBox($what, [string]$expect, [int]$skip, [scriptblock]$do, $rounds = 5) {
  $right = 0; $made = 0
  foreach ($run in 1..$rounds) {
    try {
      BoxFront; [void](Ask 'clear'); [void](Ask 'focus edit'); Keys 'k'; Start-Sleep -Milliseconds 400
      if ((Ask 'read edit') -match '10D11') { Toggle }                          # every trial starts with the keyboard off
      [void](Ask 'clear'); [void](Ask 'clear new'); [void](Ask 'focus new'); Start-Sleep -Milliseconds 300
      $before = & $do; Start-Sleep -Milliseconds 900
      $part = (Ask 'read new') -split '\|'; $stored = $part[0].Trim(); $x = @($part[1].Trim() -split ' ' | ForEach-Object { [int]$_ })
      if ($stored -notmatch '10D') {
        $notes = if ($run -le 2 -and (Test-Path $tf)) { @(Get-Content $tf | Where-Object { $_ -match ' (carry|keyboard|focus|rich-order) ' } | Select-Object -Last 24) -join '; ' } else { '' }
        Toggle; Keys 'k'; Start-Sleep -Milliseconds 500; $again = ((Ask 'read new') -split '\|')[0].Trim()
        throw "the keyboard did not come on (stored [$stored]; after one more Windows+Space and k [$again]) $notes"
      }
      if ($run -eq 1) { Pic "new-box-$what" 900 500 }
      $back = @(); foreach ($z in 1..14) { Chord @(0x11) 0x5A 200; $b = ((Ask 'read new') -split '\|')[0].Trim(); if ($back.Count -and $back[-1] -eq $b) { break }; $back += $b }
      $made++
      $falls = $x[$skip + 1] -gt $x[$skip + 2] -and $x[$skip + 2] -gt $x[$skip + 3] -and $x[$skip + 3] -gt $x[$skip + 4]
      $same = -not $before -or (($x[0..6] -join ' ') -eq $before)
      $line = $skip -ne 3 -or $x[0] -lt $x[-1]                                 # an English line keeps its English at the left
      $ok = $stored -eq $expect -and $falls -and $same -and $line; if ($ok) { $right++ }
      Say "NEWBOX $what | run $run | $(if ($ok) { 'RIGHT' } else { 'WRONG' }) | stored [$stored] | places $($x -join ' ') | $(if ($before) { "line above before: $before | " })$($part[2].Trim()) | $($part[3].Trim()) | back with Ctrl+Z: $(($back | ForEach-Object { "[$_]" }) -join ' ')"
    } catch { Say "NEWBOX $what | run $run | NOT MADE: $($_.Exception.Message) | in front: $([AB]::Front())" }
  }
  Say "NEWBOX SUM $what | right $right of $made made, $($rounds - $made) not made"
}
$five = '10D11 10D1E 10D03 10D1D 10D01'
NewBox 'empty line' $five 0 { Toggle; Keys 'kitab' }
NewBox 'after English' "0061 0062 0020 $five" 3 { Keys 'ab '; Toggle; Keys 'kitab' }
NewBox 'under a line of Arabic and English' "0643 062A 0627 0628 0020 0061 0062 000A $five" 8 { [void](Ask 'arabic new'); $y = ((Ask 'read new') -split '\|')[1].Trim() -split ' '; Toggle; Keys 'kitab'; ($y[0..6] -join ' ') }
NewBox 'under the same line, one second later' "0643 062A 0627 0628 0020 0061 0062 000A $five" 8 { [void](Ask 'arabic new'); Start-Sleep 1; $y = ((Ask 'read new') -split '\|')[1].Trim() -split ' '; Toggle; Start-Sleep 1; Keys 'kitab'; ($y[0..6] -join ' ') } 3
Say "NEWBOX record | $(if (Test-Path $tf) { @(Get-Content $tf | Where-Object { $_ -match ' rich-order ' } | Select-Object -Last 4 | ForEach-Object { ($_ -split ' ', 2)[1] }) -join '; ' } else { 'no record file' })"
# The four keys that moved in the locked design: Sakin on Shift+S, Tela on Shift+F, nothing on Shift+Q and Shift+E.
$marks = 0; $tried = 0
foreach ($run in 1..5) {
  try {
    BoxFront; [void](Ask 'clear'); [void](Ask 'focus edit'); Keys 'k'; Start-Sleep -Milliseconds 400
    if ((Ask 'read edit') -notmatch '10D11') { Toggle; [void](Ask 'clear'); Keys 'k' }
    foreach ($v in 0x53, 0x46, 0x51, 0x45) { Chord @(0x10) $v 300 }
    Start-Sleep -Milliseconds 300; $got = ((Ask 'read edit') -split '\|')[0].Trim(); $tried++; if ($got -eq '10D11 10D22 10D25') { $marks++ }
    Say "SHIFT KEYS | run $run | $(if ($got -eq '10D11 10D22 10D25') { 'RIGHT' } else { 'WRONG' }) | Ka, Shift+S, Shift+F, Shift+Q, Shift+E gave [$got]"
  } catch { Say "SHIFT KEYS | run $run | NOT MADE: $($_.Exception.Message) | in front: $([AB]::Front())" }
}
Say "SHIFT KEYS SUM | right $marks of $tried made"
Say "BOX PROGRAM | $(Ask 'bits')"
# Switched off by the person, the keyboard stays off: English typed for about four seconds after Windows+Space, in the box
# beside it, and no letter may come out Rohingya. (Once on Windows on Arm the second letter did, 2 Jan 2027.)
$stays = 0; $tried = 0
foreach ($run in 1..20) {
  try {
    BoxFront; [void](Ask 'clear'); [void](Ask 'focus edit'); Keys 'k'; Start-Sleep -Milliseconds 400
    if ((Ask 'read edit') -notmatch '10D11') { Toggle; [void](Ask 'clear'); Keys 'k'; Start-Sleep -Milliseconds 400 }
    if ((Ask 'read edit') -notmatch '10D11') { throw 'the keyboard did not come on' }
    $mark = if (Test-Path $tf) { @(Get-Content $tf).Count } else { 0 }
    Toggle; [void](Ask 'clear'); [void](Ask 'clear new'); [void](Ask 'focus new'); Start-Sleep -Milliseconds 300
    foreach ($c in 'a', 'b', 'c', 'd', 'e', 'f', 'g', 'h') { Keys $c; Start-Sleep -Milliseconds 450 }
    $tried++; $got = ((Ask 'read new') -split '\|')[0].Trim()
    if ($got -eq '0061 0062 0063 0064 0065 0066 0067 0068') { $stays++ } else {
      $notes = if (Test-Path $tf) { @(Get-Content $tf | Select-Object -Skip $mark | Where-Object { $_ -match ' (carry|keyboard) ' } | ForEach-Object { ($_ -split ' ', 2)[1] }) -join '; ' } else { 'no record file' }
      Say "STAYS OFF | run $run | WRONG | stored [$got] | $notes"
    }
  } catch { Say "STAYS OFF | run $run | NOT MADE: $($_.Exception.Message) | in front: $([AB]::Front())" }
}
Say "STAYS OFF SUM | right $stays of $tried made, $(20 - $tried) not made"
PwTrial 'program box, Windows password style' { BoxFront; [void](Ask 'focus pw1') } { Ask 'read pw1' } { BoxFront; [void](Ask 'focus edit') } { Ask 'read edit' } { [void](Ask 'clear') }
PwTrial 'program box, star character' { BoxFront; [void](Ask 'focus pw2') } { Ask 'read pw2' } { BoxFront; [void](Ask 'focus edit') } { Ask 'read edit' } { [void](Ask 'clear') }
try { $boxes | Stop-Process -Force } catch {}

if ($is32) { Say 'end of the 32-bit program'; exit 0 }

# ---- 3 and 4: a web page in Chrome (or Edge): a text area and an editable box. The page writes what it holds into
# its own title: the characters, the x of every letter, and the width of the text in its own font choice beside the
# width of the same text in RLI Sans and in Windows' fallback font (equal width = that font is the one drawn).
$page = Join-Path $work 'page.html'
Set-Content $page -Encoding UTF8 @'
<!doctype html><meta charset="utf-8"><title>AB start</title>
<style>body{font:28px "Segoe UI";margin:16px} textarea,#ce,input{font:28px "Segoe UI";width:800px;height:70px;border:2px solid #444;display:block;margin:10px 0;padding:6px} .m{position:absolute;left:-9999px;white-space:pre;font:28px "Segoe UI"}</style>
<textarea id="ta" autofocus></textarea><div id="ce" contenteditable="true" tabindex="0"></div><input id="pw" type="password" style="height:44px">
<span class="m" id="m0"></span><span class="m" id="m1" style="font-family:'RLI Sans'"></span><span class="m" id="m2" style="font-family:'Sans Serif Collection'"></span>
<script>
function hex(t){return Array.from(t).map(c=>c.codePointAt(0).toString(16).toUpperCase().padStart(4,'0')).join(' ')}
function report(){
  const el=document.activeElement, isTa=el&&el.id==='ta', t=isTa?el.value:(el&&el.id==='ce'?el.innerText.replace(/\n$/,''):(el&&el.id==='pw'?el.value:''));
  for(const i of [0,1,2]) document.getElementById('m'+i).textContent=t;
  const w=[0,1,2].map(i=>Math.round(document.getElementById('m'+i).getBoundingClientRect().width*10)/10);
  let xs=[];
  if(el&&el.id==='ce'){const n=el.firstChild; if(n&&n.nodeType===3){let i=0; for(const c of n.data){const r=document.createRange(); r.setStart(n,i); r.setEnd(n,i+c.length); xs.push(Math.round(r.getBoundingClientRect().left)); i+=c.length;}}}
  document.title=(el?el.id:'none')+' # '+hex(t)+' | x of each character: '+(isTa?'not given by a text area':xs.join(' '))+' | width in the page font '+w[0]+', in RLI Sans '+w[1]+', in the fallback font '+w[2]+' | direction '+(el?getComputedStyle(el).direction:'')+' | RLI Sans known to the page: '+document.fonts.check('28px "RLI Sans"');
}
setInterval(report,200);
</script>
'@
$chrome = @("$env:ProgramFiles\Google\Chrome\Application\chrome.exe", "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe", "${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe", "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe") | Where-Object { Test-Path $_ } | Select-Object -First 1
function Start-Browser($url, $w = 1000, $h = 520) {
  $prof = Join-Path $work "profile-$(Get-Random)"
  $before = @(Get-Process | Where-Object { $_.MainWindowHandle -ne 0 } | ForEach-Object { $_.Id })
  Start-Process $chrome -ArgumentList "--user-data-dir=`"$prof`"", '--no-first-run', '--no-default-browser-check', '--disable-sync', "--window-size=$w,$h", '--window-position=30,30', "--app=$url" | Out-Null
  Start-Sleep -Seconds 8
  $win = Get-Process | Where-Object { $_.MainWindowHandle -ne 0 -and $before -notcontains $_.Id -and $_.ProcessName -match 'chrome|msedge' } | Select-Object -First 1
  if (-not $win) { throw 'the browser window did not open' }
  $win
}
if ($chrome) {
  Say "browser: $chrome $((Get-Item $chrome).VersionInfo.FileVersion)"
  try {
    $bw = Start-Browser ('file:///' + ($page -replace '\\', '/'))
    $h = $bw.MainWindowHandle
    function PageRead { Start-Sleep -Milliseconds 500; $t = [AB]::Title($h); ($t -split ' # ', 2)[1] }
    Probe 'web page text area (Chrome)' { if (-not [AB]::ToFront($h)) { throw 'browser not in front' }; [AB]::Click(200, 80) } { PageRead } { SelectAllDelete }
    Probe 'web page editable box (Chrome)' { if (-not [AB]::ToFront($h)) { throw 'browser not in front' }; [AB]::Click(200, 175) } { PageRead } { SelectAllDelete }
    $pageClear = { [AB]::Click(200, 80); SelectAllDelete; [AB]::Click(200, 278); SelectAllDelete }
    PwTrial 'web page password field (Chrome)' { if (-not [AB]::ToFront($h)) { throw 'browser not in front' }; [AB]::Click(200, 278) } { PageRead } { if (-not [AB]::ToFront($h)) { throw 'browser not in front' }; [AB]::Click(200, 80) } { PageRead } $pageClear
    PwTrial 'web page password field after Tab (Chrome)' { if (-not [AB]::ToFront($h)) { throw 'browser not in front' }; [AB]::Click(200, 80); Chord @() 0x09 300; Chord @() 0x09 300 } { PageRead } { if (-not [AB]::ToFront($h)) { throw 'browser not in front' }; [AB]::Click(200, 80) } { PageRead } $pageClear
    Say "RESULT PASSWORD TRIALS | right $($script:pwGood) of $($script:pwTotal); could not be made $($script:pwNotMade)"
    try { $bw | Stop-Process -Force } catch {}
  } catch { Say "AB web page | NOT MADE: $($_.Exception.Message)"; $script:rows += "web page | not made" }
} else { Say 'AB web page | NOT MADE: no Chrome or Edge on this machine'; $script:rows += 'web page | not made: no browser' }

}
# ---- 5 and 6: Notepad and the Windows search box, read through Windows' accessibility interface.
function FocusedText {
  $el = [System.Windows.Automation.AutomationElement]::FocusedElement
  $cls = $el.Current.ClassName; $fw = $el.Current.FrameworkId; $txt = $null; $p = $null
  if ($el.TryGetCurrentPattern([System.Windows.Automation.TextPattern]::Pattern, [ref]$p)) { $txt = $p.DocumentRange.GetText(400) }
  elseif ($el.TryGetCurrentPattern([System.Windows.Automation.ValuePattern]::Pattern, [ref]$p)) { $txt = $p.Current.Value }
  if ($null -eq $txt) { return "not readable | control class $cls, framework $fw" }
  "$(Hex (([string]$txt) -replace '[\r\n]+$', '')) | control class $cls, framework $fw"
}
if (-not $Only) {
try {
  $np = Start-Process notepad -PassThru; Start-Sleep -Seconds 5
  $nw = Get-Process | Where-Object { $_.MainWindowHandle -ne 0 -and $_.ProcessName -match '^notepad$' } | Select-Object -First 1
  if (-not $nw) { throw 'Notepad did not open' }
  Probe 'Notepad' { if (-not [AB]::ToFront($nw.MainWindowHandle)) { throw 'Notepad not in front' } } { FocusedText } { SelectAllDelete }
  Get-Process notepad -ErrorAction SilentlyContinue | Stop-Process -Force
} catch { Say "AB Notepad | NOT MADE: $($_.Exception.Message)"; $script:rows += 'Notepad | not made' }
try {
  Probe 'Windows search box (Start)' { Chord @() 0x5B 2500 } { FocusedText } { SelectAllDelete }
  Chord @() 0x1B 500; Chord @() 0x1B 500
} catch { Say "AB search box | NOT MADE: $($_.Exception.Message)"; $script:rows += 'Windows search box | not made' }
}

# ---- 6b: the boxes of Windows that lay Rohingya out separate and left to right (search box, Settings, Notepad).
# Every way of handing the text over that has not been measured before, once, each with the stored text, the
# place of every character on the screen as the box itself reports it, and a picture at four times the size.
# The direction characters are an experiment only: the keyboard never types hidden characters.
Add-Type -ReferencedAssemblies System.Drawing -TypeDefinition @'
using System; using System.Drawing; using System.Drawing.Drawing2D; using System.Drawing.Imaging;
public static class Zoom {
  public static string Shot(int x, int y, int w, int h, int times) {
    if (w < 4 || h < 4) return "";
    using (var bmp = new Bitmap(w, h)) { using (var g = Graphics.FromImage(bmp)) g.CopyFromScreen(x, y, 0, 0, new Size(w, h));
      using (var big = new Bitmap(w * times, h * times)) { using (var g = Graphics.FromImage(big)) { g.InterpolationMode = InterpolationMode.HighQualityBicubic; g.DrawImage(bmp, 0, 0, w * times, h * times); }
        var enc = Array.Find(ImageCodecInfo.GetImageEncoders(), e => e.MimeType == "image/jpeg"); var p = new EncoderParameters(1); p.Param[0] = new EncoderParameter(System.Drawing.Imaging.Encoder.Quality, 80L);
        using (var m = new System.IO.MemoryStream()) { big.Save(m, enc, p); return Convert.ToBase64String(m.ToArray()); } } }
  }
}
'@
function Cps([int[]]$c) { -join ($c | ForEach-Object { [char]::ConvertFromUtf32($_) }) }
# The box's own report of where each character stands: "character@left-right" in screen pixels, in stored order.
function BoxPlaces {
  $el = [System.Windows.Automation.AutomationElement]::FocusedElement; $p = $null
  if (-not $el.TryGetCurrentPattern([System.Windows.Automation.TextPattern]::Pattern, [ref]$p)) { return 'the box reports no character places' }
  $start = [System.Windows.Automation.Text.TextPatternRangeEndpoint]::Start; $end = [System.Windows.Automation.Text.TextPatternRangeEndpoint]::End
  $unit = [System.Windows.Automation.Text.TextUnit]::Character
  $r = $p.DocumentRange.Clone(); $r.MoveEndpointByRange($end, $r, $start); $o = @()
  foreach ($i in 1..40) {
    if ($r.MoveEndpointByUnit($end, $unit, 1) -eq 0) { break }
    $t = $r.GetText(8); if ($t -match '^[\r\n]*$') { break }
    $rc = @($r.GetBoundingRectangles())
    $o += if ($rc.Count) { "$(Hex $t)@$([int]$rc[0].Left)-$([int]$rc[0].Right)" } else { "$(Hex $t)@none" }
    $r.MoveEndpointByRange($start, $r, $end)
  }
  $o -join '  '
}
function BoxPic($name) {
  $b = [System.Windows.Automation.AutomationElement]::FocusedElement.Current.BoundingRectangle
  if ($b.IsEmpty -or $b.Width -lt 8) { Pic $name; return }
  Say "PICTURE $name begins"; Say ([Zoom]::Shot([int]$b.Left - 6, [int]$b.Top - 6, [Math]::Min(520, [int]$b.Width + 12), [Math]::Min(80, [int]$b.Height + 12), 4)); Say "PICTURE $name ends"
}
# The record and the route file: a packaged program of Windows has a folder of its own in place of the user's.
$recFolders = @(Join-Path $env:LOCALAPPDATA 'RLI Rohingya Phonetic')
$recFolders += @(Get-ChildItem (Join-Path $env:LOCALAPPDATA 'Packages') -Directory -ErrorAction SilentlyContinue | Where-Object { $_.Name -match 'Client\.CBS|Windows\.Search|immersivecontrolpanel|WindowsNotepad|ShellExperienceHost|StartMenuExperienceHost' } | ForEach-Object { Join-Path $_.FullName 'AC\RLI Rohingya Phonetic' })
function SetRoute($n) {
  foreach ($d in $recFolders) {
    try { New-Item -ItemType Directory -Force $d -ErrorAction Stop | Out-Null; Set-Content (Join-Path $d 'trace-on') '1' -ErrorAction Stop
      if ($n) { [IO.File]::WriteAllText((Join-Path $d 'route-trial'), [string]$n) } else { Remove-Item (Join-Path $d 'route-trial') -ErrorAction SilentlyContinue } } catch {}
  }
}
# What the keyboard noted about being switched on and off, in every program, the last 30 notes by time.
function SwitchRecord { $o = @(); foreach ($d in $recFolders) { $f = Join-Path $d 'trace.txt'; if (Test-Path $f) { $o += @(Get-Content $f -ErrorAction SilentlyContinue | Where-Object { $_ -match ' (carry|keyboard) ' } | Select-Object -Last 30) } }; @($o | Sort-Object { [uint32](($_ -split ' ', 2)[0]) } | Select-Object -Last 30) -join '; ' }
function RouteRecord { $o = @(); foreach ($d in $recFolders) { $f = Join-Path $d 'trace.txt'; if (Test-Path $f) { $o += @(Get-Content $f -ErrorAction SilentlyContinue | Where-Object { $_ -match ' (route-[clm]|first\S*) ' } | Select-Object -Last 8 | ForEach-Object { ($_ -split ' ', 2)[1] }) } }; if ($o.Count) { $o -join '; ' } else { 'no record of the route in any folder' } }
$word = Cps @(0x10D11, 0x10D1E, 0x10D03, 0x10D1D, 0x10D01, 0x10D22)
$marked = @(
  @('Rohingya word after U+200F (right-to-left mark)', ((Cps @(0x200F)) + $word)),
  @('Rohingya word inside U+202B..U+202C (embedding)', ((Cps @(0x202B)) + $word + (Cps @(0x202C)))),
  @('Rohingya word inside U+2067..U+2069 (isolate)', ((Cps @(0x2067)) + $word + (Cps @(0x2069)))),
  @('Rohingya word inside U+202E..U+202C (override)', ((Cps @(0x202E)) + $word + (Cps @(0x202C))))
)
$others = @(
  @('Arabic word', (Cps @(0x643, 0x62A, 0x627, 0x628))),
  @('Hebrew word', (Cps @(0x5E9, 0x5DC, 0x5D5, 0x5DD))),
  @('NKo word', (Cps @(0x7D2, 0x7DE, 0x7CF))),
  @('Adlam word', (Cps @(0x1E900, 0x1E923, 0x1E924, 0x1E922, 0x1E925)))
)
$arabic = Cps @(0x643, 0x62A, 0x627, 0x628)
$script:routeN = 0
# Every condition starts in a box opened afresh, and says everything that was done in the box before the reading:
# the check of the keyboard itself types one letter and takes it out again.
function Routes($name, [scriptblock]$open, [scriptblock]$close) {
  function Fresh([bool]$keyboardOn) {
    try { & $close } catch {}; Start-Sleep -Milliseconds 700
    & $open; Start-Sleep -Milliseconds 800
    foreach ($try in 1..4) {
      Keys 'k'; Start-Sleep -Milliseconds 500; $got = [string](FocusedText); SelectAllDelete; Start-Sleep -Milliseconds 300
      if (($got -match '10D11') -eq $keyboardOn) { return }
      Toggle
    }
    throw "the keyboard could not be switched $(if ($keyboardOn) { 'on' } else { 'off' }) in this box (one key gave [$got])"
  }
  function Paste([string]$t) { [System.Windows.Forms.Clipboard]::SetText($t); Start-Sleep -Milliseconds 300; Chord @(0x11) 0x56 900 }
  function Line($what) {
    $script:routeN++
    $stored = try { ((FocusedText) -split '\|')[0].Trim() } catch { "not readable: $($_.Exception.Message)" }
    $places = try { BoxPlaces } catch { "not reported: $($_.Exception.Message)" }
    Say "ROUTE $name | $($script:routeN) | $what | stored [$stored] | places: $places"
    try { BoxPic "route-$($script:routeN)-$name" } catch { Pic "route-$($script:routeN)-$name" }
  }
  function Cond($what, [bool]$keyboardOn, [scriptblock]$do) {
    try { Fresh $keyboardOn; & $do; Line $what }
    catch { $script:routeN++; Say "ROUTE $name | $($script:routeN) | $what | NOT MADE: $($_.Exception.Message) | in front: $([AB]::Front())"; Pic "route-$($script:routeN)-$name-not-made" }
  }
  try {
    SetRoute 0
    & $open; Start-Sleep -Milliseconds 800
    $el = [System.Windows.Automation.AutomationElement]::FocusedElement
    Say "ROUTE $name | the box: class $($el.Current.ClassName), framework $($el.Current.FrameworkId), kind $($el.Current.ControlType.ProgrammaticName), requests it takes: $((@($el.GetSupportedPatterns()) | ForEach-Object { $_.ProgrammaticName -replace 'PatternIdentifiers.Pattern', '' }) -join ', ')"
    Cond 'keyboard off (one English letter typed and taken out), Rohingya word pasted' $false { Paste $word }
    Cond 'keyboard off, Rohingya word pasted, then Ctrl+right Shift' $false { Paste $word; Chord @(0x11) 0xA1 700 }
    Cond 'keyboard off, Rohingya word pasted, then Ctrl+right Shift, then Ctrl+left Shift' $false { Paste $word; Chord @(0x11) 0xA1 700; Chord @(0x11) 0xA0 700 }
    Cond 'keyboard off, Arabic word pasted and taken out, then Rohingya word pasted' $false { Paste $arabic; Start-Sleep -Milliseconds 400; SelectAllDelete; Start-Sleep -Milliseconds 300; Paste $word }
    Cond 'keyboard off, Arabic word pasted, Ctrl+left Shift, taken out, then Rohingya word pasted' $false { Paste $arabic; Chord @(0x11) 0xA0 700; SelectAllDelete; Start-Sleep -Milliseconds 300; Paste $word }
    Cond 'keyboard ON (one Rohingya letter typed and taken out), Rohingya word pasted' $true { Paste $word }
    foreach ($case in $marked) { $t = [string]$case[1]; Cond "experiment only: keyboard off, pasted: $($case[0])" $false { Paste $t } }
    foreach ($case in $others) { $t = [string]$case[1]; Cond "keyboard off, pasted: $($case[0])" $false { Paste $t } }
    foreach ($route in 0..6) {
      SetRoute $route
      $what = @('plain insert, as the keyboard does now', 'inside a composition', 'inside a composition, language stated', 'plain insert, language stated', 'plain insert, Arabic stated as the language', 'experiment only: before the first letter a right-to-left mark is put in and taken out again', 'experiment only: a right-to-left mark is put in with the first letter and taken out again')[$route]
      Cond "keyboard ON (one Rohingya letter typed and taken out), word typed, way $route ($what)" $true { Keys 'kitab'; Start-Sleep -Milliseconds 800 }
      if ($route) { Say "ROUTE $name | record of way $route | $(RouteRecord)" }
    }
    SetRoute 0
    Cond 'keyboard ON, word typed, then keyboard switched off and English letters typed after it' $true { Keys 'kitab'; Start-Sleep -Milliseconds 500; Toggle; Keys ' ab'; Start-Sleep -Milliseconds 500 }
  } catch { Say "ROUTE $name | NOT MADE: $($_.Exception.Message) | in front: $([AB]::Front())"; Pic "route-$name-not-made" }
  finally { SetRoute 0; try { & $close } catch {} }
}
# The search program stays in memory between uses and keeps what it has learnt: it is ended, so that each condition
# meets the box as a person meets it after signing in. Windows starts it again by itself.
if (-not $Only) {
Routes 'search box' { Chord @() 0x5B 4500 } { if ([AB]::Front() -match 'title \[Search\]') { Chord @() 0x1B 500; Chord @() 0x1B 500 }; Get-Process SearchHost -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep -Seconds 3 }
Routes 'Settings search field' { Start-Process 'ms-settings:'; Start-Sleep -Seconds 8; Chord @(0x11) 0x45 1200 } { Get-Process SystemSettings -ErrorAction SilentlyContinue | Stop-Process -Force }
Routes 'Notepad' { Start-Process notepad; Start-Sleep -Seconds 4; $w = Get-Process | Where-Object { $_.MainWindowHandle -ne 0 -and $_.ProcessName -match '^notepad$' } | Select-Object -First 1; if (-not $w -or -not [AB]::ToFront($w.MainWindowHandle)) { throw 'Notepad did not open' } } { Get-Process notepad -ErrorAction SilentlyContinue | Stop-Process -Force }
}

# ---- 6c: the first letter in an empty search box of Windows, counted. Each trial meets a box whose program has just
# been started. Right means: the letters stand from right to left, the stored text is exactly the letters of the
# design, and what Ctrl+C takes from the box is the same (no direction character anywhere).
function Wake($name, [scriptblock]$open, [scriptblock]$close, [int]$rounds = 5) {
  $five = '10D11 10D1E 10D03 10D1D 10D01'
  function Stored { try { ((FocusedText) -split '\|')[0].Trim() } catch { "not readable: $($_.Exception.Message)" } }
  function Copied { [System.Windows.Forms.Clipboard]::SetText('x'); Start-Sleep -Milliseconds 200; Chord @(0x11) 0x41 300; Chord @(0x11) 0x43 700; $t = [System.Windows.Forms.Clipboard]::GetText(); Chord @() 0x23 200; Hex $t }
  function FromRight([string]$places) { $m = [regex]::Matches($places, '10D[0-9A-F]{2}@(\d+)-'); ($m.Count -ge 4) -and ([int]$m[0].Groups[1].Value -gt [int]$m[3].Groups[1].Value) }
  # A newly started program: no key is typed to learn whether the keyboard is on, since that key would be the first
  # letter. The trial is made as it stands; if English comes out, it is made once more in another new program after
  # Windows+Space, as a person switches the keyboard on in the box.
  function Ready([bool]$switch) {
    try { & $close } catch {}; Start-Sleep -Milliseconds 700
    & $open; Start-Sleep -Milliseconds 1200
    if ($switch) { Toggle; Start-Sleep -Milliseconds 400 }
  }
  $cases = @(
    @('word typed', { Keys 'kitab'; Start-Sleep -Milliseconds 800 }, $five),
    @('word typed fast (30 ms between keys)', { Keys 'kitab' 30; Start-Sleep -Milliseconds 900 }, $five),
    @('one letter, Backspace, then the word', { Keys 'k'; Start-Sleep -Milliseconds 300; Chord @() 0x08 400; Keys 'kitab'; Start-Sleep -Milliseconds 800 }, $five),
    @('one letter, Ctrl+Z, then the word', { Keys 'k'; Start-Sleep -Milliseconds 300; Chord @(0x11) 0x5A 500; $script:afterUndo = Stored; SelectAllDelete; Start-Sleep -Milliseconds 300; Keys 'kitab'; Start-Sleep -Milliseconds 800 }, $five)
  )
  foreach ($case in $cases) {
    $right = 0; $made = 0
    foreach ($run in 1..$rounds) {
      $script:afterUndo = $null
      try {
        Ready $false; & ($case[1])
        $stored = Stored; $switched = $false
        if ($stored -notmatch '10D') { $switched = $true; Ready $true; $script:afterUndo = $null; & ($case[1]); $stored = Stored }
        if ($stored -notmatch '10D') { throw "the keyboard did not come on in the new program (stored [$stored])" } $places = try { BoxPlaces } catch { "not reported: $($_.Exception.Message)" }
        if ($run -eq 1) { try { BoxPic "wake-$name-$($case[0])" } catch {}; Pic "wake-whole-$name-$($case[0])" 1100 700 }
        $copied = Copied
        $made++
        $ok = ($stored -eq $case[2]) -and ($copied -eq $case[2]) -and (FromRight $places) -and ($null -eq $script:afterUndo -or $script:afterUndo -notmatch '200F')
        if ($ok) { $right++ }
        Say "WAKE $name | $($case[0]) | run $run | $(if ($ok) { 'RIGHT' } else { 'WRONG' }) | stored [$stored] | copied [$copied] | places: $places | keyboard $(if ($switched) { 'switched on in the box with Windows+Space' } else { 'was on' })$(if ($null -ne $script:afterUndo) { " | after Ctrl+Z the box held [$($script:afterUndo)]" })"
      } catch { Say "WAKE $name | $($case[0]) | run $run | NOT MADE: $($_.Exception.Message) | in front: $([AB]::Front())" }
    }
    Say "WAKE SUM $name | $($case[0]) | right $right of $made made, $($rounds - $made) not made"
  }
  # A box that already holds English. The English is typed with the keyboard off, then the keyboard is switched on.
  # Right means: the letters stand from right to left, the English is untouched, the Rohingya stands where the cursor
  # was, Ctrl+C gives the same text, and going back with Ctrl+Z never shows a direction character.
  function EnglishFirst([string]$english, [string]$hex) {
    foreach ($try in 1..2) {
      Ready ($try -eq 2); Keys $english; Start-Sleep -Milliseconds 400
      if ((Stored) -eq $hex) { return }
    }
    throw "the English could not be typed first (the box held [$(Stored)])"
  }
  $after = @(
    @('after English and a space', "0061 0062 0020 $five", { Toggle; Keys 'kitab' }),
    @('straight after English', "0061 0062 $five", { Chord @() 0x08 300; Toggle; Keys 'kitab' }),
    @('in front of English', "$five 0061 0062 0020", { Chord @() 0x24 300; Toggle; Keys 'kitab' }),
    @('between two English letters', "0061 $five 0062 0020", { Chord @() 0x24 300; Chord @() 0x27 300; Toggle; Keys 'kitab' }),
    @('after English, then English again', "0061 0062 0020 $five 0061 0062", { Toggle; Keys 'kitab'; Start-Sleep -Milliseconds 300; Toggle; Keys 'ab' })
  )
  foreach ($case in $after) {
    $right = 0; $made = 0
    foreach ($run in 1..$rounds) {
      try {
        EnglishFirst 'ab ' '0061 0062 0020'
        & ($case[2]); Start-Sleep -Milliseconds 900
        $stored = Stored
        if ($stored -notmatch '10D') { throw "the keyboard did not come on (stored [$stored])" }
        $places = try { BoxPlaces } catch { "not reported: $($_.Exception.Message)" }
        if ($run -eq 1) { try { BoxPic "wake-$name-$($case[0])" } catch {} }
        $copied = Copied
        $back = @(); foreach ($z in 1..10) { Chord @(0x11) 0x5A 250; $b = Stored; if ($back.Count -and $back[-1] -eq $b) { break }; $back += $b }
        $made++
        $ok = ($stored -eq $case[1]) -and ($copied -eq $case[1]) -and (FromRight $places) -and -not ($back -match '200F')
        if ($ok) { $right++ }
        Say "WAKE $name | $($case[0]) | run $run | $(if ($ok) { 'RIGHT' } else { 'WRONG' }) | stored [$stored] | copied [$copied] | places: $places | back with Ctrl+Z: $(($back | ForEach-Object { "[$_]" }) -join ' ')"
        if ($stored -ne $case[1] -and $run -le 2) { Say "WAKE $name | $($case[0]) | run $run | switching: $(SwitchRecord)" }
      } catch { Say "WAKE $name | $($case[0]) | run $run | NOT MADE: $($_.Exception.Message) | in front: $([AB]::Front())" }
    }
    Say "WAKE SUM $name | $($case[0]) | right $right of $made made, $($rounds - $made) not made"
  }
  Say "WAKE $name | record | $(RouteRecord)"
  try { & $close } catch {}
}
if ($Only -ne 'boxes') {
Wake 'search box' { Chord @() 0x5B 4500 } { if ([AB]::Front() -match 'title \[Search\]') { Chord @() 0x1B 500; Chord @() 0x1B 500 }; Get-Process SearchHost -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep -Seconds 3 }
Wake 'Settings search field' { Start-Process 'ms-settings:'; Start-Sleep -Seconds 8; Chord @(0x11) 0x45 1200 } { Get-Process SystemSettings -ErrorAction SilentlyContinue | Stop-Process -Force }
}

# ---- 7: a Google document that anyone with the link may edit (given by its owner for this test). Nothing in it is
# cleared: lines are added at its end under a heading. The stored text is read back by copying the whole document.
# Five cases typed with the Windows keyboard, once with the browser extension build loaded (its own keyboard left
# off, as it is by default) and once without it.
function DocRun([string]$label, [string]$extension) {
  $name = 'xofi valom'
  $nameHex = '10D10 10D21 10D09 10D1E 0020 10D00 10D1D 10D13 10D21 10D14'
  $prof = Join-Path $work "profile-doc-$(Get-Random)"; $port = 9333 + (Get-Random -Maximum 200)
  $before = @(Get-Process | Where-Object { $_.MainWindowHandle -ne 0 } | ForEach-Object { $_.Id })
  $a = @("--user-data-dir=`"$prof`"", '--no-first-run', '--no-default-browser-check', '--disable-sync', '--window-size=1200,800', '--window-position=30,30', "--remote-debugging-port=$port")
  if ($extension) { $a += @('--disable-features=DisableLoadExtensionCommandLineSwitch', "--disable-extensions-except=`"$extension`"", "--load-extension=`"$extension`"") }
  $a += "--app=$Doc"
  Start-Process $chrome -ArgumentList $a | Out-Null
  Start-Sleep -Seconds 14
  $gw = Get-Process | Where-Object { $_.MainWindowHandle -ne 0 -and $before -notcontains $_.Id -and $_.ProcessName -match 'chrome|msedge' } | Select-Object -First 1
  try {
    if (-not $gw) { throw 'the browser window did not open' }
    $version = (Get-Item $chrome).VersionInfo.ProductVersion
    $targets = try { @(Invoke-RestMethod "http://127.0.0.1:$port/json/list" -TimeoutSec 8) } catch { @() }
    $parts = @($targets | Where-Object { $_.url -match '^chrome-extension://' })
    foreach ($part in $parts) { Say "DOCS $label | extension part running: kind $($part.type), title [$($part.title)], file $(($part.url -replace '^chrome-extension://[a-z]+/', ''))" }
    $loaded = @($parts | Where-Object { $_.url -match '/background\.js' -or $_.title -match 'Rohingya' }).Count
    Say "DOCS $label | browser $(Split-Path $chrome -Leaf) $version | parts of the Rohingya extension build seen running: $loaded | other extension parts: $($parts.Count - $loaded)"
    if ($extension -and -not $loaded) { throw 'the extension build is not running in this browser' }
    if (-not [AB]::ToFront($gw.MainWindowHandle)) { throw 'browser not in front' }
    [AB]::Click(600, 500); Start-Sleep -Milliseconds 800
    function DocLines { Chord @(0x11) 0x41 500; Chord @(0x11) 0x43 900; Chord @(0x11) 0x23 500; $t = [System.Windows.Forms.Clipboard]::GetText(); @($t -split "`r?`n" | Where-Object { $_ -ne '' }) }
    function NewLine { Chord @(0x11) 0x23 400; Chord @() 0x0D 500 }
    if (@(DocLines).Count -lt 1) { throw 'the document could not be read back by copying' }
    NewLine
    $on = $false
    foreach ($try in 1..3) { Keys 'k'; Start-Sleep -Milliseconds 700; $last = @(DocLines)[-1]; Chord @() 0x08 400; if ((Hex $last) -match '10D11') { $on = $true; break }; Toggle }
    if (-not $on) { throw "the keyboard did not come on (last line [$(Hex $last)])" }
    Toggle; Keys "windows test machine $label"; Start-Sleep -Milliseconds 400; Toggle
    function Case([int]$n, [string]$what, [string]$expect, [scriptblock]$do) {
      $had = @(DocLines).Count
      NewLine; & $do
      if ($n -eq 1) { foreach ($t in 1..4) { Pic "docs-$label-case-1-moment-$t" 1200 800; Start-Sleep -Milliseconds 120 } }
      Start-Sleep -Milliseconds 900
      Pic "docs-$label-case-$n" 1200 800
      $all = @(DocLines); $mine = @(); if ($all.Count -gt $had) { $mine = @($all[$had..($all.Count - 1)]) } elseif ($all.Count) { $mine = @($all[-1]) }
      $stored = (@($mine | ForEach-Object { Hex $_ }) -join ' / ')
      Say "DOCS $label | case $n $what | stored $(if ($stored -eq $expect) { 'RIGHT' } else { 'WRONG' }) | [$stored] | expected [$expect] | drawn: see picture docs-$label-case-$n"
    }
    Case 1 'name at normal speed' $nameHex { Keys $name 170 }
    Case 2 'name typed fast (30 ms between keys)' $nameHex { Keys $name 30 }
    Case 3 'keys 1 2 Space, then the name, all with the Windows keyboard' "10D31 10D32 0020 $nameHex" { Keys '12 ' 170; Keys $name 170 }
    Case 4 'English "name: " with the keyboard off, then the name' "004E 0061 006D 0065 003A 0020 $nameHex" { Toggle; Keys 'name' 120; Chord @(0x10) 0xBA 200; Keys ' ' 120; Toggle; Keys $name 170 }
    Case 5 'name, Enter, English line, Enter, name' "$nameHex / 0045 006E 0067 006C 0069 0073 0068 0020 006C 0069 006E 0065 / $nameHex" { Keys $name 170; Chord @() 0x0D 500; Toggle; Keys 'english line' 120; Toggle; Chord @() 0x0D 500; Keys $name 170 }
    Toggle
  } catch { Say "DOCS $label | NOT MADE: $($_.Exception.Message) | in front: $([AB]::Front())"; Pic "docs-$label-not-made" 1200 800 }
  finally { try { Get-Process | Where-Object { $_.ProcessName -match 'chrome|msedge' -and $before -notcontains $_.Id } | Stop-Process -Force -ErrorAction SilentlyContinue } catch {} }
}
if ($Doc -and $chrome) {
  Say "DOCS | fonts with Rohingya letters known to Windows: $(@((New-Object System.Drawing.Text.InstalledFontCollection).Families | Where-Object { $_.Name -match 'Rohingya|RLI|Sans Serif Collection' } | ForEach-Object { $_.Name }) -join ', ')"
  DocRun 'with the extension build' (Join-Path $PSScriptRoot 'docs-extension')
  DocRun 'without the extension' ''
}
Say 'AB TABLE'
foreach ($row in $script:rows) { Say "AB ROW | $row" }

# ---- 8: Windows on Arm: why the keyboard does not come on in the two search boxes. Setup registers a forwarder there,
# which leads each kind of program to its own keyboard file. Measured: which keyboard files the two programs have loaded,
# as Setup registers the keyboard and with the ARM64 file registered in the forwarder's place (on this test machine
# only, put back afterwards), and what Windows itself recorded about the files.
if ($Only -ne 'boxes' -and $env:PROCESSOR_ARCHITECTURE -eq 'ARM64') {
  try {
    $dir = Split-Path (Get-ChildItem $env:ProgramFiles, ${env:ProgramFiles(x86)} -Recurse -Filter 'RLIRohingyaPhonetic-arm64x.dll' -ErrorAction SilentlyContinue | Select-Object -First 1).FullName
    $entry = 'HKLM:\SOFTWARE\Classes\CLSID\{B9D4760F-4C07-44E5-86C5-54B783A942D2}\InprocServer32'
    $was = (Get-ItemProperty $entry).'(default)'
    Say "ARM | registered file: $was"
    foreach ($f in Get-ChildItem $dir -Filter '*.dll') { Say "ARM | $($f.Name) | $($f.Length) bytes | may be read by: $(((Get-Acl $f.FullName).Access | ForEach-Object { "$($_.IdentityReference)=$($_.FileSystemRights)" }) -join '; ')" }
    $programs = @(@('SearchHost', { Chord @() 0x5B 4500 }), @('SystemSettings', { Start-Process 'ms-settings:'; Start-Sleep -Seconds 8; Chord @(0x11) 0x45 1200 }))
    foreach ($way in @(@('as registered by Setup', $was), @('ARM64 file registered directly', (Join-Path $dir 'RLIRohingyaPhonetic-aarch64.dll')), @('as registered by Setup, again', $was))) {
      Set-ItemProperty $entry '(default)' $way[1]
      foreach ($pg in $programs) {
        foreach ($try in 1..3) {
          Get-Process $pg[0] -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep -Seconds 3
          & ($pg[1]); if ($try -gt 1) { Toggle }; Keys 'kitab'; Start-Sleep -Milliseconds 900
          $gave = try { ((FocusedText) -split '\|')[0].Trim() } catch { 'not readable' }
          $mods = @(Get-Process $pg[0] -ErrorAction SilentlyContinue | ForEach-Object { try { $all = @($_.Modules); "process $($_.Id), $($all.Count) files: $((@($all | Where-Object { $_.ModuleName -match 'RLIRohingya|^msctf|TextInput' } | ForEach-Object { $_.ModuleName })) -join ', ')" } catch { "process $($_.Id) not readable: $($_.Exception.Message)" } })
          Say "ARM | $($way[0]) | $($pg[0]) | try $try $(if ($try -gt 1) { 'after Windows+Space' } else { 'as started' }) | five keys gave [$gave] | $($mods -join ' || ')"
          Chord @() 0x1B 500
        }
      }
    }
    Set-ItemProperty $entry '(default)' $was
    foreach ($pg in $programs) { & ($pg[1]); Say "ARM | $($pg[0]) | rules of Windows for files it may load: $(try { ((Get-ProcessMitigation -Id (Get-Process $pg[0] | Select-Object -First 1).Id -ErrorAction Stop).BinarySignature | Out-String) -replace '\s+', ' ' } catch { "not readable: $($_.Exception.Message)" })"; Chord @() 0x1B 500 }
    $noted = @(Get-WinEvent -LogName 'Microsoft-Windows-CodeIntegrity/Operational' -MaxEvents 1000 -ErrorAction SilentlyContinue | Where-Object { $_.Message -match 'RLIRohingya' })
    Say "ARM | Windows' own record of refused files names the keyboard $($noted.Count) times"
    $noted | Select-Object -First 6 | ForEach-Object { Say "ARM | Windows' record $($_.Id) | $($_.Message -replace '\s+', ' ')" }
  } catch { Say "ARM | NOT MADE: $($_.Exception.Message)" }
}
