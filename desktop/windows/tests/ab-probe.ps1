# One comparison in every kind of text box: the same two words are (A) typed with the Rohingya keyboard, key by key,
# and (B) put in as the identical characters with the keyboard off (pasted). After each, the program is asked what it
# stored and where it drew every letter, and a picture of the box is printed into the log. Where B is wrong as well,
# the program draws Rohingya wrongly by itself; where only A is wrong, the keyboard is the cause.
param([string]$Setup)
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

# Every frame of the search box while the first letters are typed (the same recorder as the Word trials), to see
# whether a person ever sees the right-to-left mark or the letters standing the other way for a moment.
Add-Type -ReferencedAssemblies System.Drawing, System.Windows.Forms -TypeDefinition @'
using System; using System.Drawing; using System.Drawing.Imaging; using System.Runtime.InteropServices;
public static class Frames {
  [StructLayout(LayoutKind.Sequential)] struct RECT { public int l, t, r, b; }
  [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] public static extern bool SetCaretBlinkTime(uint ms);
  static System.Threading.Thread worker; static volatile bool going; static int taken;
  static System.Collections.Generic.List<byte[]> kept = new System.Collections.Generic.List<byte[]>(); static int w, h, stride;
  static byte[] Grab(Rectangle r) {
    using (var bmp = new Bitmap(r.Width, r.Height, PixelFormat.Format32bppRgb)) {
      using (var g = Graphics.FromImage(bmp)) g.CopyFromScreen(r.X, r.Y, 0, 0, r.Size);
      var d = bmp.LockBits(new Rectangle(0, 0, r.Width, r.Height), ImageLockMode.ReadOnly, PixelFormat.Format32bppRgb);
      stride = d.Stride; var a = new byte[d.Stride * r.Height]; Marshal.Copy(d.Scan0, a, 0, a.Length); bmp.UnlockBits(d); return a; }
  }
  static bool Same(byte[] a, byte[] b) { if (a.Length != b.Length) return false; for (int i = 0; i < a.Length; i += 4) if (a[i] != b[i] || a[i + 1] != b[i + 1] || a[i + 2] != b[i + 2]) return false; return true; }
  public static void Start(IntPtr window) {
    RECT q; GetWindowRect(window, out q); var s = System.Windows.Forms.Screen.PrimaryScreen.Bounds;
    var r = Rectangle.Intersect(new Rectangle(q.l, q.t, q.r - q.l, q.b - q.t), s); w = r.Width; h = r.Height;
    kept.Clear(); taken = 0; going = true;
    worker = new System.Threading.Thread(() => { while (going) { try { var a = Grab(r); taken++; if (kept.Count == 0 || !Same(a, kept[kept.Count - 1])) { if (kept.Count < 240) kept.Add(a); } } catch { } System.Threading.Thread.Sleep(25); } });
    worker.IsBackground = true; worker.Start();
  }
  // "taken kept | JPEG text" ; the picture holds at most `most` frames
  public static string Stop(int most) {
    going = false; if (worker != null) worker.Join(3000);
    if (kept.Count == 0) return "0 0 |";
    int x0 = w, y0 = h, x1 = -1, y1 = -1; var first = kept[0];
    foreach (var a in kept) for (int y = 0; y < h; y++) { int o = y * stride; for (int x = 0; x < w; x++) { int i = o + x * 4; if (a[i] != first[i] || a[i + 1] != first[i + 1] || a[i + 2] != first[i + 2]) { if (x < x0) x0 = x; if (x > x1) x1 = x; if (y < y0) y0 = y; if (y > y1) y1 = y; } } }
    if (x1 < 0) return taken + " " + kept.Count + " |";
    x0 = Math.Max(0, x0 - 8); y0 = Math.Max(0, y0 - 8); x1 = Math.Min(w - 1, x1 + 8); y1 = Math.Min(h - 1, y1 + 8);
    int cw = x1 - x0 + 1, ch = y1 - y0 + 1, n = Math.Min(most, kept.Count);
    using (var sheet = new Bitmap(cw, (ch + 2) * n, PixelFormat.Format32bppRgb)) {
      using (var g = Graphics.FromImage(sheet)) g.Clear(Color.Red);
      for (int k = 0; k < n; k++) {
        var a = kept[k];
        var d = sheet.LockBits(new Rectangle(0, k * (ch + 2), cw, ch), ImageLockMode.WriteOnly, PixelFormat.Format32bppRgb);
        for (int y = 0; y < ch; y++) Marshal.Copy(a, (y0 + y) * stride + x0 * 4, new IntPtr(d.Scan0.ToInt64() + (long)y * d.Stride), cw * 4);
        sheet.UnlockBits(d);
      }
      using (var m = new System.IO.MemoryStream()) {
        var codec = Array.Find(ImageCodecInfo.GetImageEncoders(), c => c.FormatID == ImageFormat.Jpeg.Guid);
        var ps = new EncoderParameters(1); ps.Param[0] = new EncoderParameter(System.Drawing.Imaging.Encoder.Quality, 80L);
        sheet.Save(m, codec, ps); return taken + " " + kept.Count + " | " + Convert.ToBase64String(m.ToArray()); }
    }
  }
}
'@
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
# ---- 1 and 2: a classic Windows text box (class Edit) and a formatted one (RichEdit), in a small program of their own.
# The program itself reports its text, the place of every character and the font in use, into a file, when asked.
$work = Join-Path $env:TEMP 'ab-probe'; New-Item -ItemType Directory -Force $work | Out-Null
$hostScript = Join-Path $work 'boxes.ps1'
Set-Content $hostScript -Encoding UTF8 @'
param($work)
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type -TypeDefinition 'using System; using System.Runtime.InteropServices; public static class W { [DllImport("user32.dll")] public static extern IntPtr SendMessageW(IntPtr h, uint m, IntPtr w, IntPtr l); [DllImport("user32.dll")] public static extern IntPtr GetWindowLongPtrW(IntPtr h, int i); [DllImport("user32.dll", CharSet = CharSet.Unicode)] public static extern int GetClassNameW(IntPtr h, System.Text.StringBuilder s, int n); public static string Class(IntPtr h) { var s = new System.Text.StringBuilder(128); GetClassNameW(h, s, 128); return s.ToString(); } }'
$f = New-Object Windows.Forms.Form; $f.Text = 'AB boxes'; $f.Width = 900; $f.Height = 440; $f.StartPosition = 'Manual'; $f.Left = 40; $f.Top = 40; $f.TopMost = $true
$e = New-Object Windows.Forms.TextBox; $e.Left = 20; $e.Top = 20; $e.Width = 840; $e.Font = New-Object Drawing.Font('Segoe UI', 24)
$r = New-Object Windows.Forms.RichTextBox; $r.Left = 20; $r.Top = 110; $r.Width = 840; $r.Height = 120; $r.Font = New-Object Drawing.Font('Segoe UI', 24)
$p1 = New-Object Windows.Forms.TextBox; $p1.Left = 20; $p1.Top = 245; $p1.Width = 400; $p1.Font = New-Object Drawing.Font('Segoe UI', 18); $p1.UseSystemPasswordChar = $true
$p2 = New-Object Windows.Forms.TextBox; $p2.Left = 20; $p2.Top = 305; $p2.Width = 400; $p2.Font = New-Object Drawing.Font('Segoe UI', 18); $p2.PasswordChar = [char]'*'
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
    '^focus pw1' { $f.Activate(); $p1.Focus(); $out = 'ok' }
    '^focus pw2' { $f.Activate(); $p2.Focus(); $out = 'ok' }
    '^read pw1' { $out = Hex $p1.Text }
    '^read pw2' { $out = Hex $p2.Text }
    '^read edit' {
      $xs = @(); for ($i = 0; $i -lt $e.Text.Length; $i++) { if (-not [char]::IsLowSurrogate($e.Text[$i])) { $xs += $e.GetPositionFromCharIndex($i).X } }
      $hf = [W]::SendMessageW($e.Handle, 0x31, [IntPtr]::Zero, [IntPtr]::Zero); $fn = if ($hf -ne [IntPtr]::Zero) { [Drawing.Font]::FromHfont($hf).Name } else { 'system font' }
      $out = "$(Hex $e.Text) | x of each character: $($xs -join ' ') | font of the box: $fn | right-to-left reading set on the box: $((([long][W]::GetWindowLongPtrW($e.Handle, -20)) -band 0x2000) -ne 0) | window class $([W]::Class($e.Handle))"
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
$boxes = Start-Process powershell -ArgumentList '-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', $hostScript, $work -PassThru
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
function BoxFront { $boxes.Refresh(); if (-not [AB]::ToFront($boxes.MainWindowHandle)) { throw "the box window is not in front: $([AB]::Front())" } }
Probe 'classic text box (Edit)' { BoxFront; [void](Ask 'focus edit') } { Ask 'read edit' } { [void](Ask 'clear'); [void](Ask 'focus edit') }
Probe 'formatted text box (RichEdit)' { BoxFront; [void](Ask 'focus rich') } { Ask 'read rich' } { [void](Ask 'clear'); [void](Ask 'focus rich') } 'kitab salam' { [void](Ask 'font rich'); Start-Sleep -Milliseconds 600; Say "AB formatted text box (RichEdit) | B2 the pasted text given RLI Sans by the program itself | $(Ask 'read rich')"; Pic 'formatted text box (RichEdit)-B2-program-font'
  [void](Ask 'rtl rich'); Start-Sleep -Milliseconds 700; Say "AB formatted text box (RichEdit) | B3 the same text, RLI Sans and the box set right to left by the program itself | $(Ask 'read rich')"; Pic 'formatted text box (RichEdit)-B3-program-font-and-right-to-left'
  [void](Ask 'arabic rich'); Start-Sleep -Milliseconds 700; Say "AB formatted text box (RichEdit) | B4 two Arabic words put in by the program, box left to right | $(Ask 'read rich')"; Pic 'formatted text box (RichEdit)-B4-Arabic'
  [void](Ask 'ltr rich'); Start-Sleep -Milliseconds 400 }
$tf = Join-Path $env:LOCALAPPDATA 'RLI Rohingya Phonetic\trace.txt'
Say "AB record of the keyboard for the older formatted box | $(if (Test-Path $tf) { @(Get-Content $tf | Where-Object { $_ -match ' (rich20|read5) ' } | ForEach-Object { ($_ -split ' ', 2)[1] }) -join '; ' } else { 'no record file' })"
PwTrial 'program box, Windows password style' { BoxFront; [void](Ask 'focus pw1') } { Ask 'read pw1' } { BoxFront; [void](Ask 'focus edit') } { Ask 'read edit' } { [void](Ask 'clear') }
PwTrial 'program box, star character' { BoxFront; [void](Ask 'focus pw2') } { Ask 'read pw2' } { BoxFront; [void](Ask 'focus edit') } { Ask 'read edit' } { [void](Ask 'clear') }
try { $boxes | Stop-Process -Force } catch {}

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

# ---- 5 and 6: Notepad and the Windows search box, read through Windows' accessibility interface.
function FocusedText {
  $el = [System.Windows.Automation.AutomationElement]::FocusedElement
  $cls = $el.Current.ClassName; $fw = $el.Current.FrameworkId; $txt = $null; $p = $null
  if ($el.TryGetCurrentPattern([System.Windows.Automation.TextPattern]::Pattern, [ref]$p)) { $txt = $p.DocumentRange.GetText(400) }
  elseif ($el.TryGetCurrentPattern([System.Windows.Automation.ValuePattern]::Pattern, [ref]$p)) { $txt = $p.Current.Value }
  if ($null -eq $txt) { return "not readable | control class $cls, framework $fw" }
  "$(Hex (([string]$txt) -replace '[\r\n]+$', '')) | control class $cls, framework $fw"
}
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
function RouteRecord { $o = @(); foreach ($d in $recFolders) { $f = Join-Path $d 'trace.txt'; if (Test-Path $f) { $o += @(Get-Content $f -ErrorAction SilentlyContinue | Where-Object { $_ -match ' (route-[clm]|first) ' } | Select-Object -Last 4 | ForEach-Object { ($_ -split ' ', 2)[1] }) } }; if ($o.Count) { $o -join '; ' } else { 'no record of the route in any folder' } }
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
Routes 'search box' { Chord @() 0x5B 4500 } { if ([AB]::Front() -match 'title \[Search\]') { Chord @() 0x1B 500; Chord @() 0x1B 500 }; Get-Process SearchHost -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep -Seconds 3 }
Routes 'Settings search field' { Start-Process 'ms-settings:'; Start-Sleep -Seconds 8; Chord @(0x11) 0x45 1200 } { Get-Process SystemSettings -ErrorAction SilentlyContinue | Stop-Process -Force }
Routes 'Notepad' { Start-Process notepad; Start-Sleep -Seconds 4; $w = Get-Process | Where-Object { $_.MainWindowHandle -ne 0 -and $_.ProcessName -match '^notepad$' } | Select-Object -First 1; if (-not $w -or -not [AB]::ToFront($w.MainWindowHandle)) { throw 'Notepad did not open' } } { Get-Process notepad -ErrorAction SilentlyContinue | Stop-Process -Force }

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
        Ready $false
        # Run 1: every frame of the attempt whose letters are counted (the first attempt, or the one after Windows+Space).
        $rec = { param([string]$tag) [Frames]::Start([AB]::GetForegroundWindow()); try { & ($case[1]) } finally { $fp = ([Frames]::Stop(40)) -split ' \| ?', 2; $script:framesLine = "WAKE FRAMES $name | $($case[0]) | $tag | screen copies and frames that differ from the one before: $($fp[0])"; $script:framesPic = if ($fp.Count -gt 1) { $fp[1] } else { '' } } }
        if ($run -eq 1) { & $rec 'first attempt' } else { & ($case[1]) }
        $stored = Stored; $switched = $false
        if ($stored -notmatch '10D') { $switched = $true; Ready $true; $script:afterUndo = $null; if ($run -eq 1) { & $rec 'after Windows+Space' } else { & ($case[1]) }; $stored = Stored }
        if ($run -eq 1 -and $script:framesLine) { Say $script:framesLine; if ($script:framesPic) { Say "PICTURE wake-frames-$name-$($case[0]) begins"; Say $script:framesPic; Say "PICTURE wake-frames-$name-$($case[0]) ends" }; $script:framesLine = $null }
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
  # A box that already holds English: the keyboard leaves it as it is (no mark passes through), reported as it stands.
  try {
    Ready $false; Keys 'kitab'; Start-Sleep -Milliseconds 500
    $wasOn = (Stored) -match '10D'; SelectAllDelete; Start-Sleep -Milliseconds 300
    Ready $false; if ($wasOn) { Toggle }; Keys 'ab '; Start-Sleep -Milliseconds 400; Toggle; Keys 'kitab'; Start-Sleep -Milliseconds 800
    Say "WAKE $name | English already in the box, then the word | stored [$(Stored)] | places: $(try { BoxPlaces } catch { 'not reported' }) | copied [$(Copied)]"
    try { BoxPic "wake-$name-after-English" } catch {}
  } catch { Say "WAKE $name | English already in the box | NOT MADE: $($_.Exception.Message)" }
  Say "WAKE $name | record | $(RouteRecord)"
  try { & $close } catch {}
}
Wake 'search box' { Chord @() 0x5B 4500 } { if ([AB]::Front() -match 'title \[Search\]') { Chord @() 0x1B 500; Chord @() 0x1B 500 }; Get-Process SearchHost -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep -Seconds 3 }
Wake 'Settings search field' { Start-Process 'ms-settings:'; Start-Sleep -Seconds 8; Chord @(0x11) 0x45 1200 } { Get-Process SystemSettings -ErrorAction SilentlyContinue | Stop-Process -Force }

Say 'AB TABLE'
foreach ($row in $script:rows) { Say "AB ROW | $row" }

# ---- Windows on Arm: why the keyboard stays off in the Start menu's search and in Settings (run 28, 1 Jan 2027:
# it came on in every desktop program, Notepad and Chrome there, and in none of these two). Measuring only.
if ($env:PROCESSOR_ARCHITECTURE -eq 'ARM64') {
  try {
    $dir = Join-Path $env:ProgramFiles 'Rohingya Language Institute\RLI Rohingya Phonetic'
    $clsid = '{B9D4760F-4C07-44E5-86C5-54B783A942D2}'
    Say "ARM | registered file: $((Get-ItemProperty "HKLM:\SOFTWARE\Classes\CLSID\$clsid\InprocServer32" -ErrorAction SilentlyContinue).'(default)')"
    foreach ($f in 'RLIRohingyaPhonetic-arm64x.dll', 'RLIRohingyaPhonetic-aarch64.dll', 'RLIRohingyaPhonetic-x86_64.dll') {
      $p = Join-Path $dir $f
      if (Test-Path $p) { Say "ARM | $f | access: $(((Get-Acl $p).Access | ForEach-Object { "$($_.IdentityReference)=$($_.FileSystemRights)" }) -join '; ')" } else { Say "ARM | $f | not there" }
    }
    $t = Join-Path $PSScriptRoot '..\out\tsftest-arm64.exe'
    if (Test-Path $t) {
      foreach ($mode in '--load', '--load-system32') { Say "ARM | tsftest-arm64 $mode forwarder | $((& $t $mode (Join-Path $dir 'RLIRohingyaPhonetic-arm64x.dll') 2>&1) -join ' / ')" }
    } else { Say 'ARM | tsftest-arm64.exe not in the candidate' }
    # Which keyboard files the two programs have loaded after the keyboard was asked for in them.
    foreach ($pg in @(@('SearchHost', { Chord @() 0x5B 4500 }), @('SystemSettings', { Start-Process 'ms-settings:'; Start-Sleep -Seconds 8; Chord @(0x11) 0x45 1200 }))) {
      & ($pg[1]); Toggle; Keys 'k'; Start-Sleep -Milliseconds 800
      $mods = @(Get-Process $pg[0] -ErrorAction SilentlyContinue | ForEach-Object { try { $_.Modules | Where-Object { $_.ModuleName -match 'RLIRohingya' } | ForEach-Object { $_.FileName } } catch { "not readable: $($_.Exception.Message)" } })
      Say "ARM | $($pg[0]) | keyboard files loaded: [$($mods -join ', ')] | one key gave [$(try { ((FocusedText) -split '\|')[0].Trim() } catch { 'not readable' })]"
      Chord @() 0x1B 500; Get-Process $pg[0] -ErrorAction SilentlyContinue | Stop-Process -Force; Start-Sleep -Seconds 2
    }
  } catch { Say "ARM | NOT MADE: $($_.Exception.Message)" }
}
