# Excel and PowerPoint trials on a test machine. Office and the keyboard are already installed there by the Word
# trials, which run first. Every letter is a real key press; after each trial the program itself is asked what it
# stored. Right Alt with a key writes the English sign of that key: in an open cell and in a text box; on a sheet with
# no cell open the key stays Excel's and nothing is written.
param([int]$Runs = 5)
$ErrorActionPreference = 'Stop'
function Say([string]$s) { Write-Host $s }
Add-Type -ReferencedAssemblies System.Drawing, System.Windows.Forms -TypeDefinition @'
using System; using System.Drawing; using System.Drawing.Imaging; using System.Runtime.InteropServices; using System.Text;
public static class Keys6 {
  [StructLayout(LayoutKind.Sequential)] struct KI { public ushort vk, scan; public uint flags, time; public IntPtr extra; }
  [StructLayout(LayoutKind.Explicit, Size = 40)] struct INPUT { [FieldOffset(0)] public uint type; [FieldOffset(8)] public KI ki; }
  [DllImport("user32.dll", SetLastError = true)] static extern uint SendInput(uint n, INPUT[] a, int size);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool BringWindowToTop(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int how);
  [DllImport("user32.dll")] public static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll")] public static extern IntPtr GetKeyboardLayout(uint thread);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowTextW(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassNameW(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] static extern bool AttachThreadInput(uint a, uint b, bool on);
  [DllImport("kernel32.dll")] static extern uint GetCurrentThreadId();
  static void One(ushort vk, bool up) { var a = new INPUT[1]; a[0].type = 1; a[0].ki.vk = vk; a[0].ki.flags = (up ? 2u : 0u) | ((vk == 0x5B || vk == 0xA5 || vk == 0x23) ? 1u : 0u); SendInput(1, a, 40); }
  // one key with the keys held while it is pressed
  public static void Chord(ushort[] held, ushort vk) { foreach (var m in held) One(m, false); One(vk, false); System.Threading.Thread.Sleep(30); One(vk, true); for (int i = held.Length - 1; i >= 0; i--) One(held[i], true); }
  public static string Front() { IntPtr h = GetForegroundWindow(); var t = new StringBuilder(200); var c = new StringBuilder(100); GetWindowTextW(h, t, 200); GetClassNameW(h, c, 100); uint pid; GetWindowThreadProcessId(h, out pid); return "class [" + c + "] title [" + t + "] process " + pid; }
  public static bool ToFront(IntPtr h) {
    if (GetForegroundWindow() == h) return true;
    uint pid; uint theirs = GetWindowThreadProcessId(GetForegroundWindow(), out pid), mine = GetCurrentThreadId();
    One(0x12, false); One(0x12, true);                 // an Alt press lets this program ask for the front
    if (theirs != 0 && theirs != mine) AttachThreadInput(mine, theirs, true);
    ShowWindow(h, 9); BringWindowToTop(h); SetForegroundWindow(h);
    if (theirs != 0 && theirs != mine) AttachThreadInput(mine, theirs, false);
    System.Threading.Thread.Sleep(400);
    return GetForegroundWindow() == h;
  }
  // the language number of the keyboard that is on in the window in front
  public static int Language() { uint pid; uint t = GetWindowThreadProcessId(GetForegroundWindow(), out pid); return (int)((long)GetKeyboardLayout(t) & 0xFFFF); }
  [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc f, IntPtr l);
  delegate bool EnumProc(IntPtr h, IntPtr l);
  [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
  // the visible windows of one program, front to back
  public static string WindowsOf(uint pid) { var o = new StringBuilder(); EnumWindows((h, l) => { uint p; GetWindowThreadProcessId(h, out p); if (p == pid && IsWindowVisible(h)) { var t = new StringBuilder(200); var c = new StringBuilder(100); GetWindowTextW(h, t, 200); GetClassNameW(h, c, 100); o.Append("[" + c + " | " + t + "] "); } return true; }, IntPtr.Zero); return o.ToString(); }
  [DllImport("user32.dll")] static extern bool PostMessageW(IntPtr h, uint msg, IntPtr w, IntPtr l);
  // Word's own first-run dialogs (sign-in offer, licence notice) stand in front of the page: each is closed by its close button's message
  public static string CloseDialogs(uint pid) { var o = new StringBuilder(); EnumWindows((h, l) => { uint p; GetWindowThreadProcessId(h, out p); if (p == pid && IsWindowVisible(h)) { var t = new StringBuilder(200); var c = new StringBuilder(100); GetWindowTextW(h, t, 200); GetClassNameW(h, c, 100); if (c.ToString() == "NUIDialog") { PostMessageW(h, 0x0010, IntPtr.Zero, IntPtr.Zero); o.Append("[" + t + "] "); } } return true; }, IntPtr.Zero); return o.ToString(); }
  // the screen at half size as JPEG text, for the log
  public static string ShotText() { var b = System.Windows.Forms.Screen.PrimaryScreen.Bounds; using (var bmp = new Bitmap(b.Width, b.Height)) { using (var g = Graphics.FromImage(bmp)) g.CopyFromScreen(b.X, b.Y, 0, 0, b.Size); using (var small = new Bitmap(bmp, new Size(b.Width / 2, b.Height / 2))) using (var m = new System.IO.MemoryStream()) { var enc = Array.Find(ImageCodecInfo.GetImageEncoders(), e => e.MimeType == "image/jpeg"); var ps = new EncoderParameters(1); ps.Param[0] = new EncoderParameter(System.Drawing.Imaging.Encoder.Quality, 45L); small.Save(m, enc, ps); return Convert.ToBase64String(m.ToArray()); } } }
  public static string Shot(string path) { var b = System.Windows.Forms.Screen.PrimaryScreen.Bounds; using (var bmp = new Bitmap(b.Width, b.Height)) { using (var g = Graphics.FromImage(bmp)) g.CopyFromScreen(b.X, b.Y, 0, 0, b.Size); bmp.Save(path, ImageFormat.Png); } return path; }
}
'@

$kit = '10D11 10D1E 10D03 10D1D 10D01 10D22'; $sal = '10D0F 10D1D 10D13 10D1D 10D14'; $hel = '0068 0065 006C 006C 006F'; $helCap = '0048 0065 006C 006C 006F'
function CodePoints([string]$t) { $o = @(); for ($i = 0; $i -lt $t.Length; $i++) { if ([char]::IsHighSurrogate($t[$i]) -and $i + 1 -lt $t.Length) { $o += '{0:X}' -f [char]::ConvertToUtf32($t, $i); $i++ } else { $o += '{0:X4}' -f [int]$t[$i] } }; $o -join ' ' }
function Pic($name) { Say "PICTURE $name begins"; Say ([Keys6]::ShotText()); Say "PICTURE $name ends" }
function K([string]$t, $ms = 170) { foreach ($c in $t.ToCharArray()) { $v = switch ([string]$c) { ' ' { 0x20 } '.' { 0xBE } default { [int][char]([string]$c).ToUpper() } }; [Keys6]::Chord(@(), [uint16]$v); Start-Sleep -Milliseconds $ms } }
function Key([uint16]$vk, $ms = 250) { [Keys6]::Chord(@(), $vk); Start-Sleep -Milliseconds $ms }
function RAlt([uint16]$vk, [switch]$Shift) { $held = if ($Shift) { [uint16[]]@(0xA5, 0x10) } else { [uint16[]]@(0xA5) }; [Keys6]::Chord($held, $vk); Start-Sleep -Milliseconds 350 }
function Toggle { [Keys6]::Chord(@(0x5B), 0x20); Start-Sleep -Milliseconds 1500 }
$script:total = 0; $script:good = 0; $script:notMade = 0
# a build with the recorder writes times and counts (never text) into this file; a release build has no recorder
$recFile = Join-Path $env:LOCALAPPDATA 'RLI Rohingya Phonetic\trace.txt'; $script:recShown = 0
function RecCount { if (Test-Path $recFile) { @(Get-Content $recFile).Count } else { 0 } }
function RecSince($n) { if (Test-Path $recFile) { $l = @(Get-Content $recFile | Select-Object -Skip $n | ForEach-Object { ($_ -split ' ', 2)[1] }); if ($l.Count -gt 70) { $l = $l[0..69] }; $l -join '; ' } else { 'no record file' } }
# one case, $Runs times. $do types and returns what the program stored, as code points
function Case($program, $id, $name, $want, [scriptblock]$do) {
  $good = 0
  foreach ($r in 1..$Runs) {
    $script:total++
    try {
      $c0 = RecCount; $script:c1 = 0
      $got = [string](& $do $r)
      $ok = @($want | Where-Object { $got -ceq $_ }).Count -gt 0
      if ($ok) { $good++; $script:good++ }
      Say "RESULT $program $id $name run $r | $(if ($ok) { 'PASS' } else { 'FAIL' }) | stored [$got]$(if (-not $ok) { " wanted [$($want -join '] or [')]" })"
      if ($r -eq 1) { Pic "$program-$id" }
      if (($r -eq 1 -and -not $ok) -or ($r -le 2 -and $id -match 'right-Alt-[FG]$|^leave')) { Say "   record $program $id run $r | $(RecSince ([Math]::Max($c0, $script:c1)))" }
    } catch { $script:notMade++; Say "RESULT $program $id $name run $r | NOT MADE | $($_.Exception.Message) | in front: $([Keys6]::Front())"; if ($r -eq 1) { Pic "$program-$id-not-made" } }
  }
  Say "RESULT SUM $program $id $name | $good of $Runs right"
}

# Windows' own keys for switching the input language (Alt+Shift by default): what this machine has set
try { $tg = Get-ItemProperty 'HKCU:\Keyboard Layout\Toggle' -ErrorAction Stop; Say "switching keys of Windows | Hotkey [$($tg.Hotkey)] Language Hotkey [$($tg.'Language Hotkey')] Layout Hotkey [$($tg.'Layout Hotkey')] (1 Alt+Shift, 2 Ctrl+Shift, 3 none, 4 grave accent)" } catch { Say 'switching keys of Windows | nothing set: the default of Windows applies (left Alt+Shift switches the language)' }
# ---------------- Excel
$xl = $null
try {
  $xl = New-Object -ComObject Excel.Application
  $xl.Visible = $true; $xl.DisplayAlerts = $false
  Start-Sleep -Seconds 10
  $wb = $xl.Workbooks.Add(); $ws = $wb.ActiveSheet
  Start-Sleep -Seconds 3
  $xid = [uint32](Get-Process EXCEL | Select-Object -First 1).Id
  foreach ($try in 1..5) { $closed = [Keys6]::CloseDialogs($xid); if (-not $closed) { break }; Say "dialog of Excel closed: $closed"; Start-Sleep -Seconds 3 }
  Say "Excel $($xl.Version) build $($xl.Build)"
  function XFront { if (-not [Keys6]::ToFront([IntPtr]$xl.Hwnd)) { throw "Excel's window is not in front" } }
  # what a cell holds; while a cell is still open Excel answers no question: then the cell is left with Escape and that is said
  function XRead($addr) {
    # Right after Enter Excel may still be busy and answer no question: asked again for two seconds before a cell counts as open.
    foreach ($wait in 1..8) { try { return (CodePoints ([string]$ws.Range($addr).Formula)) } catch { Start-Sleep -Milliseconds 250 } }
    try { CodePoints ([string]$ws.Range($addr).Formula) } catch { Key 0x1B; Key 0x1B; Start-Sleep -Milliseconds 400; "a cell was still open; after Escape: $(CodePoints ([string]$ws.Range($addr).Formula))" } }
  function XGo($addr) { XFront; $ws.Range($addr).Select() | Out-Null; $ws.Range($addr).ClearContents() | Out-Null; Start-Sleep -Milliseconds 400 }
  function XDone { Key 0x1B 150; Key 0x1B 150 }
  # the keyboard on or off, told by what one key writes into a cell
  function XKeyboard([bool]$on) {
    foreach ($try in 1..4) {
      XGo 'Z1'; $c0 = RecCount; K 'k'; $r1 = RecSince $c0; $c0 = RecCount; K 'i'; $r1b = RecSince $c0; Key 0x0D; $v1 = XRead 'Z1'; XDone
      XGo 'Z1'; Key 0x71; $c0 = RecCount; K 'k'; $r2 = RecSince $c0; Key 0x0D; $v2 = XRead 'Z1'; XDone
      if ($script:recShown -lt 3) { $script:recShown++; Say "   Excel record | first key on the closed cell: $r1"; Say "   Excel record | second key in the cell it opened: $r1b"; Say "   Excel record | key in the cell opened with F2: $r2" }
      Say ("   Excel keyboard check, try $try | a key on the closed cell stored [$v1] | a key in the cell opened with F2 stored [$v2] | language number 0x{0:X4}" -f [Keys6]::Language())
      if (($v1 -match '10D11') -ne ($v2 -match '10D11')) { Say '   Excel keyboard check | the closed cell and the open cell DIFFER' }
      $is = $v2 -match '10D11'
      if ($is -eq $on) { return }
      Toggle
    }
    throw "the keyboard could not be switched $(if ($on) { 'on' } else { 'off' })"
  }
  XKeyboard $true
  Case 'EXCEL' 'typing-1' 'cell: one word, Enter' @($kit) { param($r) XKeyboard $true; XGo "A$($r + 1)"; K 'kitab'; Key 0x0D; $g = XRead "A$($r + 1)"; XDone; $g }
  Case 'EXCEL' 'typing-2' 'cell: two words, Enter' @("$kit 0020 $sal") { param($r) XGo "B$($r + 1)"; K 'kitab salam'; Key 0x0D; $g = XRead "B$($r + 1)"; XDone; $g }
  Case 'EXCEL' 'typing-3' 'cell: Rohingya word, keyboard off, English word' @("$kit 0020 $hel") { param($r) XKeyboard $true; XGo "C$($r + 1)"; K 'kitab '; Toggle; K 'hello'; Key 0x0D; $g = XRead "C$($r + 1)"; XDone; Toggle; $g }
  XKeyboard $true
  $signs = @(@('1', 0x31, $false, '0031'), @('Shift+1', 0x31, $true, '0021'), @('7', 0x37, $false, '0037'), @('Shift+7', 0x37, $true, '0026'),
             @('full stop', 0xBE, $false, '002E'), @('Shift+slash', 0xBF, $true, '003F'), @('a', 0x41, $false, '0061'), @('Shift+a', 0x41, $true, '0041'))
  $col = 4
  foreach ($s in $signs) {
    $col++; $c = [string][char](64 + $col); $vk = [uint16]$s[1]; $sh = [bool]$s[2]
    Case 'EXCEL' "right-Alt-$c" "open cell: a letter, then right Alt+$($s[0])" @("10D11 $($s[3])") { param($r) XKeyboard $true; $script:c1 = RecCount; XGo "$c$($r + 1)"; K 'k'; RAlt $vk -Shift:$sh; Key 0x0D; $g = XRead "$c$($r + 1)"; XDone; $g }
  }
  Case 'EXCEL' 'right-Alt-F2' 'cell opened with F2: right Alt+1' @('0031') { param($r) XKeyboard $true; $script:c1 = RecCount; XGo "N$($r + 1)"; Key 0x71; RAlt 0x31; Key 0x0D; $g = XRead "N$($r + 1)"; XDone; $g }
  Case 'EXCEL' 'right-Alt-sheet' 'sheet with no cell open: right Alt+1 stays a key of Excel, nothing is written' @('') { param($r) XGo "O$($r + 1)"; RAlt 0x31; Start-Sleep -Milliseconds 400; XDone; $g = XRead "O$($r + 1)"; XDone; $g }
  # Keys that wait while a cell opens must never be typed anywhere else. Two ways of leaving in that moment:
  # Escape at once after the key, and another program brought to the front at once after the key.
  Case 'EXCEL' 'leave-Escape' 'a letter on a closed cell and Escape at once: nothing is written, then or later' @(' | ') { param($r)
    XKeyboard $true; $script:c1 = RecCount; XGo "Q$($r + 1)"
    [Keys6]::Chord([uint16[]]@(), [uint16]0x4B); [Keys6]::Chord([uint16[]]@(), [uint16]0x1B)
    Start-Sleep -Milliseconds 1600; $g1 = XRead "Q$($r + 1)"; XDone; "$g1 | $(XRead "Q$($r + 1)")" }
  $other = Start-Process notepad -PassThru; Start-Sleep -Seconds 4
  $otherWin = (Get-Process -Id $other.Id -ErrorAction SilentlyContinue).MainWindowHandle
  Case 'EXCEL' 'leave-window' 'a letter on a closed cell and another program in front at once: nothing reaches the other program' @('other program: nothing') { param($r)
    XKeyboard $true; $script:c1 = RecCount; XGo "R$($r + 1)"
    [System.Windows.Forms.Clipboard]::Clear()
    [Keys6]::Chord([uint16[]]@(), [uint16]0x4B)
    if (-not [Keys6]::ToFront([IntPtr]$otherWin)) { throw 'the other program did not come to the front' }
    Start-Sleep -Milliseconds 1600
    [Keys6]::Chord([uint16[]]@(0x11), [uint16]0x41); Start-Sleep -Milliseconds 200; [Keys6]::Chord([uint16[]]@(0x11), [uint16]0x43); Start-Sleep -Milliseconds 400
    $got = [string][System.Windows.Forms.Clipboard]::GetText()
    [Keys6]::Chord([uint16[]]@(), [uint16]0x2E); Start-Sleep -Milliseconds 200
    XFront; Start-Sleep -Milliseconds 300; XDone; $cell = XRead "R$($r + 1)"
    Say "   leave-window run $r | the cell left behind holds [$cell]"
    if ($got -eq '') { 'other program: nothing' } else { "other program got [$(CodePoints $got)]" } }
  try { Stop-Process -Id $other.Id -Force } catch {}
  function XBox($r, $colNo) { $s = $ws.Shapes.AddTextbox(1, 60 + 220 * $colNo, 160 + 40 * $r, 200, 30); XFront; $s.Select() | Out-Null; Start-Sleep -Milliseconds 500; $s }
  function XBoxRead($s) { XDone; Start-Sleep -Milliseconds 300; CodePoints ([string]$s.TextFrame2.TextRange.Text) }
  Case 'EXCEL' 'right-Alt-box-1' 'text box: a letter, then right Alt+1' @('10D11 0031') { param($r) XKeyboard $true; $script:c1 = RecCount; $s = XBox $r 0; K 'k'; RAlt 0x31; XBoxRead $s }
  Case 'EXCEL' 'right-Alt-box-2' 'text box: a letter, then right Alt+Shift+1' @('10D11 0021') { param($r) XKeyboard $true; $script:c1 = RecCount; $s = XBox $r 1; K 'k'; RAlt 0x31 -Shift; XBoxRead $s }
  Case 'EXCEL' 'typing-box' 'text box: one word and a space' @("$kit 0020") { param($r) XKeyboard $true; $script:c1 = RecCount; $s = XBox $r 2; K 'kitab '; XBoxRead $s }
  Say "cell fonts | $(@('A2', 'B2', 'E2') | ForEach-Object { "$_ $($ws.Range($_).Font.Name)" })"
  Pic 'EXCEL-sheet-at-the-end'
  XKeyboard $false
} catch { Say "EXCEL TRIALS: NOT MADE FROM HERE ($($_.Exception.Message)) | in front: $([Keys6]::Front())"; Pic 'EXCEL-stopped' }
finally { try { if ($xl) { $xl.DisplayAlerts = $false; foreach ($b in @($xl.Workbooks)) { $b.Close($false) }; $xl.Quit() } } catch {}; Get-Process EXCEL -ErrorAction SilentlyContinue | Stop-Process -Force }

# ---------------- PowerPoint
$pp = $null
try {
  $pp = New-Object -ComObject PowerPoint.Application
  $pp.Visible = -1
  Start-Sleep -Seconds 10
  $pres = $pp.Presentations.Add(); $sl = $pres.Slides.Add(1, 12)
  Start-Sleep -Seconds 3
  $pid2 = [uint32](Get-Process POWERPNT | Select-Object -First 1).Id
  foreach ($try in 1..5) { $closed = [Keys6]::CloseDialogs($pid2); if (-not $closed) { break }; Say "dialog of PowerPoint closed: $closed"; Start-Sleep -Seconds 3 }
  Say "PowerPoint $($pp.Version) build $($pp.Build)"
  try { $pp.ActiveWindow.WindowState = 3; $pp.ActiveWindow.View.Zoom = 100 } catch { Say "PowerPoint window size not set: $($_.Exception.Message)" }
  function PBox { foreach ($old in @($sl.Shapes)) { $old.Delete() }; $s = $sl.Shapes.AddTextbox(1, 30, 120, 880, 160); $s.TextFrame.TextRange.Font.Size = 80
    if (-not [Keys6]::ToFront([IntPtr]$pp.HWND)) { throw "PowerPoint's window is not in front" }
    $s.TextFrame.TextRange.Select() | Out-Null; Start-Sleep -Milliseconds 600; $s }
  function PRead($s) { Start-Sleep -Milliseconds 700; CodePoints ([string]$s.TextFrame.TextRange.Text) }
  function PDetail($s) { $d = @(); foreach ($run in $s.TextFrame2.TextRange.Runs()) { $d += "[$(CodePoints ([string]$run.Text))] font $($run.Font.Name) / complex-script font $($run.Font.NameComplexScript)" }; "$($d -join ' ; ') | paragraph direction $($s.TextFrame.TextRange.ParagraphFormat.TextDirection) (1 left-to-right, 2 right-to-left), alignment $($s.TextFrame.TextRange.ParagraphFormat.Alignment)" }
  function PKeyboard([bool]$on) {
    foreach ($try in 1..4) {
      $s = PBox; K 'k'; $is = (PRead $s) -match '10D11'
      if ($is -eq $on) { return }
      Toggle
    }
    throw "the keyboard could not be switched $(if ($on) { 'on' } else { 'off' })"
  }
  PKeyboard $true
  Case 'POWERPOINT' '1' 'text box: one word and a space' @("$kit 0020") { param($r) PKeyboard $true; $s = PBox; K 'kitab '; $g = PRead $s; Say "   detail 1-$r | $(PDetail $s)"; $g }
  Case 'POWERPOINT' '2' 'text box: two words' @("$kit 0020 $sal 0020") { param($r) $s = PBox; K 'kitab salam '; $g = PRead $s; Say "   detail 2-$r | $(PDetail $s)"; $g }
  Case 'POWERPOINT' '3' 'text box: Rohingya word, keyboard off, English word' @("$kit 0020 $hel 0020", "$kit 0020 $helCap 0020") { param($r) PKeyboard $true; $s = PBox; K 'kitab '; Toggle; K 'hello '; $g = PRead $s; Say "   detail 3-$r | $(PDetail $s)"; Toggle; $g }
  Case 'POWERPOINT' '4' 'text box: a letter, then right Alt+1' @('10D11 0031') { param($r) PKeyboard $true; $s = PBox; K 'k'; RAlt 0x31; $g = PRead $s; Key 0x1B 150; $g }
  PKeyboard $false
} catch { Say "POWERPOINT TRIALS: NOT MADE FROM HERE ($($_.Exception.Message)) | in front: $([Keys6]::Front())"; Pic 'POWERPOINT-stopped' }
finally { try { if ($pp) { foreach ($p in @($pp.Presentations)) { $p.Saved = -1; $p.Close() }; $pp.Quit() } } catch {}; Get-Process POWERPNT -ErrorAction SilentlyContinue | Stop-Process -Force }
Say "RESULT OFFICE TRIALS | right $($script:good) of $($script:total); could not be made $($script:notMade)"
