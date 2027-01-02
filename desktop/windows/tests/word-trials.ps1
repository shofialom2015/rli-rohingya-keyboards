# Word trials on a test machine: Microsoft Word (the edition without a sign-in window) is installed unactivated from
# Microsoft's own deployment tool, the
# keyboard is switched on with Windows+Space and every letter is a real key press. After each trial Word itself is
# asked what it stored: the text, the four font places and the language of every character, and the right-to-left
# mark of every run. The twelve cells and their keys are those of the 60-trial round (12 cells, 5 runs each).
param([string]$Setup, [int]$Runs = 5, [string[]]$Cells, [string]$Pictures = 'word-pictures', [switch]$KeepWord)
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
// Every frame while typing: one window is copied from the screen about thirty times a second; a frame that differs
// from the one before it is kept. At the end the kept frames, cut to the part of the window that changed, are put
// under each other in one picture, first frame on top.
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
[void][Frames]::SetCaretBlinkTime([uint32]::MaxValue)   # a steady cursor: a blink is not a frame of its own
New-Item -ItemType Directory -Force $Pictures | Out-Null
$Pictures = (Resolve-Path $Pictures).Path

# ---- Word and the keyboard on this machine
$exe = 'C:\Program Files\Microsoft Office\root\Office16\WINWORD.EXE'
if (-not (Test-Path $exe)) {
  $work = Join-Path $env:TEMP 'office'; New-Item -ItemType Directory -Force $work | Out-Null
  Set-Content (Join-Path $work 'word.xml') @'
<Configuration>
  <Add OfficeClientEdition="64" Channel="PerpetualVL2024">
    <Product ID="ProPlus2024Volume">
      <Language ID="en-us" />
      <ExcludeApp ID="Access" /><ExcludeApp ID="Groove" /><ExcludeApp ID="Lync" /><ExcludeApp ID="OneDrive" />
      <ExcludeApp ID="OneNote" /><ExcludeApp ID="Outlook" /><ExcludeApp ID="Publisher" /><ExcludeApp ID="Teams" /><ExcludeApp ID="Bing" />
    </Product>
  </Add>
  <Display Level="None" AcceptEULA="TRUE" />
  <Updates Enabled="FALSE" />
</Configuration>
'@
  Invoke-WebRequest 'https://officecdn.microsoft.com/pr/wsus/setup.exe' -OutFile (Join-Path $work 'setup.exe') -UseBasicParsing
  $sig = Get-AuthenticodeSignature (Join-Path $work 'setup.exe')
  if ($sig.Status -ne 'Valid' -or $sig.SignerCertificate.Subject -notmatch 'O=Microsoft Corporation') { Say 'WORD TRIALS: NOT MADE (the deployment tool is not signed by Microsoft)'; exit 3 }
  $p = Start-Process (Join-Path $work 'setup.exe') -ArgumentList '/configure', (Join-Path $work 'word.xml') -PassThru -Wait
  Say "Word installed by Microsoft's deployment tool: exit $($p.ExitCode)"
}
if (-not (Test-Path $exe)) { Say 'WORD TRIALS: NOT MADE (Word is not on this machine)'; exit 3 }
Say "Word $((Get-Item $exe).VersionInfo.FileVersion) on Windows $([Environment]::OSVersion.Version)"
if ($Setup) {
  $p = Start-Process (Resolve-Path $Setup).Path -ArgumentList '/S' -PassThru -Wait
  Say "keyboard Setup: exit $($p.ExitCode), file sha256 $((Get-FileHash $Setup -Algorithm SHA256).Hash.ToLower())"
  Start-Sleep -Seconds 15
}
Say "language list: $((Get-WinUserLanguageList | ForEach-Object { $_.LanguageTag + ' ' + ($_.InputMethodTips -join ',') }) -join ' ; ')"
New-Item 'HKCU:\Software\Microsoft\Office\16.0\Common\General' -Force | Out-Null
Set-ItemProperty 'HKCU:\Software\Microsoft\Office\16.0\Common\General' ShownFirstRunOptin 1 -Type DWord

# a build with the recorder writes times and counts (never text) beside this file; a release build has no recorder
$traceDir = Join-Path $env:LOCALAPPDATA 'RLI Rohingya Phonetic'; $traceFile = Join-Path $traceDir 'trace.txt'
New-Item -ItemType Directory -Force $traceDir | Out-Null; Set-Content (Join-Path $traceDir 'trace-on') 'on'
function Trace-Count { if (Test-Path $traceFile) { @(Get-Content $traceFile).Count } else { 0 } }
function Trace-Since($n) { if (Test-Path $traceFile) { @(Get-Content $traceFile | Select-Object -Skip $n | ForEach-Object { $w = $_ -split ' '; "$($w[1]) $($w[2]) $($w[3]) $($w[4])" }) -join '; ' } else { 'no record file' } }
function Pic6($name) { Say "PICTURE $name begins"; Say ([Keys6]::ShotText()); Say "PICTURE $name ends" }
function Mid6($label) { Start-Sleep -Milliseconds 500; $f = $x.Selection.Font; Say "   while typing $label | cursor $($f.NameAscii)/$($f.NameOther)/$($f.NameBi) | $(@(Each6 $x.Selection.Paragraphs.Item(1).Range | Group-Object { "$($_.asc)/$($_.oth)/$($_.bi)/$($_.lang)" } | ForEach-Object { "$($_.Name): $(@($_.Group | ForEach-Object { $_.c }) -join ' ')" }) -join ' ; ')" }
$x = New-Object -ComObject Word.Application
$x.Visible = $true; $x.DisplayAlerts = 0
Start-Sleep -Seconds 12
$script:doc = $null
function Front { $h = [IntPtr]$x.ActiveWindow.Hwnd; if (-not [Keys6]::ToFront($h)) { Say "   Word is not in front: $([Keys6]::Front())"; return $false }; $true }
function New-Doc { if ($script:doc) { $script:doc.Saved = $true; $script:doc.Close([ref]0) }; $script:doc = $x.Documents.Add(); Start-Sleep -Milliseconds 900; $x.ActiveWindow.View.Zoom.Percentage = 150; [void](Front) }
# Which keyboard is on. Windows' own answer (the language number of the window in front) is used where the start-up
# check below shows that it follows Windows+Space; otherwise the presses are counted.
$script:byNumber = $false; $script:on = $false
function Is-On { if ($script:byNumber) { [Keys6]::Language() -ne 0x0409 } else { $script:on } }
function Toggle { [Keys6]::Chord(@(0x5B), 0x20); Start-Sleep -Milliseconds 1500; $script:on = -not $script:on }
function On-Kb { for ($i = 0; $i -lt 3 -and -not (Is-On); $i++) { Toggle }; if (-not (Is-On)) { throw 'NOT MADE: the keyboard could not be switched on' } }
function Off { for ($i = 0; $i -lt 3 -and (Is-On); $i++) { Toggle } }
function K6([string]$t, $ms = 170) { foreach ($c in $t.ToCharArray()) { $v = switch ([string]$c) { ' ' { 0x20 } '.' { 0xBE } default { [int][char]([string]$c).ToUpper() } }; [Keys6]::Chord(@(), [uint16]$v); Start-Sleep -Milliseconds $ms } }
function Key([uint16]$vk, $ms = 200) { [Keys6]::Chord(@(), $vk); Start-Sleep -Milliseconds $ms }
# every character of a range with its font places, its language and its place on the screen
function Each6($rg) { $o = @(); foreach ($ch in $rg.Characters) { $u = [string]$ch.Text; if ($u -match '^[\r\a]') { continue }
    $c = if ($u.Length -ge 2 -and [char]::IsHighSurrogate($u[0])) { '{0:X}' -f [char]::ConvertToUtf32($u, 0) } else { '{0:X4}' -f [int]$u[0] }
    $l = 0; $t = 0; $w = 0; $h = 0; try { $x.ActiveWindow.GetPoint([ref]$l, [ref]$t, [ref]$w, [ref]$h, $ch) } catch { $l = $null }
    $o += [pscustomobject]@{ c = $c; x = $l; asc = $ch.Font.NameAscii; oth = $ch.Font.NameOther; fe = $ch.Font.NameFarEast; bi = $ch.Font.NameBi; lang = $ch.LanguageID } }; $o }
# right-to-left mark of every Rohingya run, from Word's own XML of that range
function Marks6($rg) { $d = New-Object Xml.XmlDocument; $d.PreserveWhitespace = $true; $d.LoadXml($rg.WordOpenXML); $m = New-Object Xml.XmlNamespaceManager($d.NameTable); $m.AddNamespace('w', 'http://schemas.openxmlformats.org/wordprocessingml/2006/main'); $n = 0; $no = 0
  foreach ($q in $d.SelectNodes('//w:body//w:r[w:t]', $m)) { $t = -join ($q.SelectNodes('w:t', $m) | ForEach-Object { $_.InnerText }); if ($t -notmatch '[\uD800-\uDBFF]') { continue }; $n++; if (-not $q.SelectSingleNode('w:rPr/w:rtl', $m)) { $no++ } }
  [pscustomobject]@{ n = $n; no = $no } }
function PF($b) { if ($b) { 'PASS' } else { 'FAIL' } }
$kit = '10D11 10D1E 10D03 10D1D 10D01 10D22'; $sal = '10D0F 10D1D 10D13 10D1D 10D14'; $hel = '0068 0065 006C 006C 006F'; $helCap = '0048 0065 006C 006C 006F'
$fallback = 'Sans Serif Collection'
$script:total = 0; $script:good = 0; $script:notMade = 0
# one cell. $place gives the range that is read; $type does the typing; $want = the allowed stored texts
function Cell6($cell, $name, [scriptblock]$place, [scriptblock]$type, $want, [scriptblock]$read = $null, [scriptblock]$extra = $null) {
  if ($Cells -and $Cells -notcontains $cell) { return }
  $good = 0
  foreach ($r in 1..$Runs) {
    $script:total++
    try {
      New-Doc; Off; $f = $x.Selection.Font; $was = $f.NameAscii
      [void](& $place); Start-Sleep -Milliseconds 400; $t0 = Trace-Count
      if (-not (Front)) { throw "NOT MADE: Word's window is not in front" }
      [Frames]::Start([IntPtr]$x.ActiveWindow.Hwnd)
      try { & $type; Start-Sleep -Milliseconds 900 } finally { $fr = [Frames]::Stop(40) }
      $fp = $fr -split ' \| ?', 2; Say "   frames $cell-$r | screen copies and frames that differ from the one before: $($fp[0])"
      if ($fp.Count -gt 1 -and $fp[1]) { Say "PICTURE frames-$cell-round-$r begins"; Say $fp[1]; Say "PICTURE frames-$cell-round-$r ends" }
      $rg = if ($read) { & $read } else { $script:doc.Content }
      $e = @(Each6 $rg); $got = @($e | ForEach-Object { $_.c }) -join ' '
      $wl = if ($want -is [scriptblock]) { @(& $want) } else { $want }   # a cell whose text is known only after typing
      $tx = @($wl | Where-Object { $got -ceq $_ }).Count -gt 0
      $ro = @($e | Where-Object { $_.c -match '^10D' }); $en = @($e | Where-Object { $_.c -match '^00[4-7]' })
      $fo = $ro.Count -gt 0 -and -not @($ro | Where-Object { $_.bi -ne 'RLI Sans' }).Count
      $nofb = -not @($e | Where-Object { $_.asc -eq $fallback -or $_.oth -eq $fallback -or $_.bi -eq $fallback -or $_.fe -eq $fallback }).Count
      $fe = -not @($en | Where-Object { $_.asc -ne $was }).Count
      $mk = Marks6 $rg; $mo = $mk.n -gt 0 -and $mk.no -eq 0
      $or = $true; $pr = $null; $why = ''
      foreach ($q in $e) { if ($q.c -match '^10D[012]' -and $q.c -notmatch '^10D2[2-7]') { if ($null -ne $pr -and $null -ne $q.x -and $q.x -ge $pr) { $or = $false; $why = "$($q.c) at $($q.x) is not left of $pr" }; $pr = $q.x } elseif ($q.c -match '^00[4-7]') { $pr = $null } }
      if ($extra) { $more = & $extra $e; if ($more -ne 'ok') { $or = $false; $why += " $more" } }
      $all = $tx -and $fo -and $nofb -and $fe -and $mo -and $or
      if ($all) { $good++; $script:good++ }
      Say "RESULT WORD $cell $name run $r | $(PF $all) | text $(PF $tx), Rohingya font $(PF $fo), no fallback font stored $(PF $nofb), English font $(PF $fe), right-to-left mark $(PF $mo), order $(PF $or) | stored [$got]$(if (-not $tx) { " wanted [$($wl -join ' or ')]" }) runs $($mk.n) without mark $($mk.no) $why"
      Say "   fonts $cell-$r (Ascii/Other/FarEast/Bi/language) | $(@($e | Group-Object { "$($_.asc)/$($_.oth)/$($_.fe)/$($_.bi)/$($_.lang)" } | ForEach-Object { "$($_.Name): $(@($_.Group | ForEach-Object { $_.c }) -join ' ')" }) -join ' ; ')"
      Say "   line $cell-$r | paragraph direction $($rg.Paragraphs.Item(1).ReadingOrder) (0 right-to-left, 1 left-to-right), part of the document $($rg.StoryType)"
      if ($r -eq 1) { Say "   record $cell-$r | $(Trace-Since $t0)" }
      if ($r -eq 1 -and $cell -in '9', '11') {
        $wx = [string]$rg.Paragraphs.Item(1).Range.WordOpenXML
        Say "   xml $cell | parts: $(@([regex]::Matches($wx, 'pkg:name="([^"]+)"') | ForEach-Object { $_.Groups[1].Value }) -join ' ')"
        foreach ($mm in [regex]::Matches($wx, '(?s)<w:(body|hdr)[ >].*?</w:(body|hdr)>')) { $v = $mm.Value -replace '<w:sectPr.*?</w:sectPr>', '<w:sectPr/>'; Say "   xml $cell | $($v.Substring(0, [Math]::Min(6000, $v.Length)))" }
      }
      if ($r -eq 1) { [void][Keys6]::Shot((Join-Path $Pictures "cell-$cell.png")) }
      if ($r -eq 1 -and $cell -in '7', '9', '10', '11', '12') { Pic6 "cell-$cell" }
    } catch {
      $script:notMade++
      Say "RESULT WORD $cell $name run $r | NOT MADE | $($_.Exception.Message) | in front: $([Keys6]::Front())"
      [void][Keys6]::Shot((Join-Path $Pictures "cell-$cell-run-$r-not-made.png"))
    }
    Off
  }
  Say "RESULT SUM WORD $cell $name | $good of $Runs right"
}
try {
  Say "Word window at the start: $([Keys6]::Front()); windows of Word: $((Get-Process WINWORD | ForEach-Object MainWindowTitle) -join ' ; ')"
  $wordId = [uint32](Get-Process WINWORD)[0].Id
  foreach ($try in 1..6) { $closed = [Keys6]::CloseDialogs($wordId); if (-not $closed) { break }; Say "first-run dialog of Word closed: $closed"; Start-Sleep -Seconds 3 }
  Say "windows of Word now: $([Keys6]::WindowsOf($wordId))"
  New-Doc; Start-Sleep -Seconds 4
  foreach ($try in 1..4) { $closed = [Keys6]::CloseDialogs($wordId); if (-not $closed) { break }; Say "dialog of Word closed: $closed"; Start-Sleep -Seconds 3 }
  Say "windows of Word with a document: $([Keys6]::WindowsOf($wordId))"
  if (-not (Get-Process WINWORD -ErrorAction SilentlyContinue)) { Say 'WORD TRIALS: NOT MADE (Word closed with its first-run dialog)'; exit 3 }
  [void](Front); [void][Keys6]::Shot((Join-Path $Pictures 'start.png'))
  # Start-up check: does Windows+Space switch the keyboard in this Word, and does Windows' language number show it?
  $n0 = [Keys6]::Language(); K6 'k'; $t0 = $doc.Content.Text.TrimEnd([char]13)
  # A plain English key that leaves no letter means the page is not taking keys yet (seen once in five runs on a
  # fresh machine): that is the test machine's start, so the page is made again and asked again, and it is said.
  foreach ($again in 1..3) {
    if ($t0) { break }
    Say "start-up check | an English key left no letter in Word (try $again); in front: $([Keys6]::Front()); windows of Word: $([Keys6]::WindowsOf($wordId))"
    Pic6 "start-no-letter-$again"
    $closed = [Keys6]::CloseDialogs($wordId); if ($closed) { Say "dialog of Word closed: $closed" }
    Start-Sleep -Seconds 4; New-Doc; Start-Sleep -Seconds 3; [void](Front)
    K6 'k'; $t0 = $doc.Content.Text.TrimEnd([char]13)
  }
  [Keys6]::Chord(@(0x5B), 0x20); Start-Sleep -Milliseconds 2000; [void](Front)
  $n1 = [Keys6]::Language(); K6 'k'; $t1 = $doc.Content.Text.TrimEnd([char]13)
  [void][Keys6]::Shot((Join-Path $Pictures 'after-switch.png'))
  [Keys6]::Chord(@(0x5B), 0x20); Start-Sleep -Milliseconds 2000; [void](Front)
  $n2 = [Keys6]::Language(); K6 'k'; $t2 = $doc.Content.Text.TrimEnd([char]13)
  $codes = { param($t) (@($t.ToCharArray() | ForEach-Object { '{0:X4}' -f [int]$_ }) -join ' ') }
  Say ("start-up check | language number 0x{0:X4} text [{1}] | after Windows+Space 0x{2:X4} text [{3}] | after a second 0x{4:X4} text [{5}] | in front: {6}" -f $n0, (& $codes $t0), $n1, (& $codes $t1), $n2, (& $codes $t2), [Keys6]::Front())
  $script:byNumber = $n1 -ne $n0 -and $n2 -eq $n0
  $switched = $t1 -match '[\uD800-\uDBFF]'
  Say "start-up check | Windows+Space switches the keyboard in Word: $switched; Windows' language number follows it: $($script:byNumber)"
  if (-not $switched) { Say "windows of Word: $([Keys6]::WindowsOf([uint32](Get-Process WINWORD)[0].Id))"; Say 'PICTURE screen begins'; Say ([Keys6]::ShotText()); Say 'PICTURE screen ends' }
  if (-not $switched) { Say 'WORD TRIALS: NOT MADE (Windows+Space did not switch the keyboard on this machine)'; exit 3 }
  Cell6 '1' 'new document, one word' { $doc.Content } { On-Kb; K6 'kitab ' } @("$kit 0020")
  Say "keyboard file loaded in this Word: $(@((Get-Process WINWORD).Modules | Where-Object { $_.ModuleName -match 'RLIRohingya' } | ForEach-Object { "$($_.FileName) sha256 $((Get-FileHash $_.FileName -Algorithm SHA256).Hash.ToLower())" }) -join ' ; ')"
  Cell6 '2' 'after English with a space' { $doc.Content } { K6 'hello '; On-Kb; K6 'kitab ' } @("$hel 0020 $kit 0020", "$helCap 0020 $kit 0020")
  Cell6 '2m' 'after English with a space, read in the middle of the word' { $doc.Content } { K6 'hello '; On-Kb; Mid6 'keyboard on'; K6 'k'; Mid6 'k'; K6 'it'; Mid6 'kit'; Pic6 'after-English-middle-of-word'; K6 'ab '; Mid6 'kitab space'; Pic6 'after-English-word-finished' } @("$hel 0020 $kit 0020", "$helCap 0020 $kit 0020")
  Cell6 '9m' 'table cell, read in the middle of the word' { $script:tc = $doc.Tables.Add($doc.Range(0, 0), 2, 2).Cell(1, 1); $tc.Select(); $x.Selection.Collapse(1); $doc.UndoClear(); $tc.Range } { On-Kb; Mid6 'keyboard on'; K6 'kit'; Mid6 'kit'; K6 'ab '; Mid6 'kitab space' } @("$kit 0020") { $script:tc.Range }
  Cell6 '3' 'after English without a space' { $doc.Content } { K6 'hello'; On-Kb; K6 'kitab ' } @("$hel $kit 0020", "$helCap $kit 0020")
  Cell6 '4' 'second Rohingya word' { $doc.Content } { On-Kb; K6 'kitab salam ' } @("$kit 0020 $sal 0020")
  Cell6 '5' 'English after a Rohingya word' { $doc.Content } { On-Kb; K6 'kitab '; Off; K6 'hello ' } @("$kit 0020 $hel 0020")
  Cell6 '6' 'one letter added inside a finished word' { $doc.Content } { On-Kb; K6 'kitab '; Start-Sleep -Milliseconds 400; $x.Selection.SetRange(4, 4); Start-Sleep -Milliseconds 400; K6 'm'; Key 0x23 } @('10D11 10D1E 10D14 10D03 10D1D 10D01 10D22 0020')
  Cell6 '7' 'two letters added at the end of a finished word' { $doc.Content } { On-Kb; K6 'kitab '; Start-Sleep -Milliseconds 400; $x.Selection.SetRange(12, 12); Start-Sleep -Milliseconds 400; K6 'ma'; Key 0x23 } @("$kit 10D14 10D1D 0020", '10D11 10D1E 10D03 10D1D 10D01 10D14 10D1D 0020')
  # A word chosen from the suggestion row (Up arrow, Enter), then English: the chosen word must keep RLI Sans, get its
  # mark and leave English in its own font. The stored text counts only if a longer word than the typed 'kit' came in.
  Cell6 'w' 'word chosen from the suggestion row, then English' { $doc.Content } { On-Kb; K6 'kit'; Start-Sleep -Milliseconds 700; Pic6 'suggestion-row'; Key 0x26 300; Key 0x0D 700; $script:chosenW = @(Each6 $doc.Content | ForEach-Object { $_.c }) -join ' '; Off; K6 ' hello ' } { if ($script:chosenW -match '^10D11 10D1E 10D03( 10D[0-3][0-9A-F])+') { @(@(Each6 $doc.Content | ForEach-Object { $_.c }) -join ' ') } else { @('a longer word than the typed one, after Up arrow and Enter') } }
  Cell6 'wE' 'after English, a word chosen from the suggestion row' { $doc.Content } { K6 'hello '; On-Kb; K6 'kit'; Start-Sleep -Milliseconds 700; Pic6 'suggestion-row-after-English'; Key 0x26 300; Key 0x0D 700; $script:chosenW = @(Each6 $doc.Content | ForEach-Object { $_.c }) -join ' ' } { if ($script:chosenW -match '^00(48|68) 0065 006C 006C 006F 0020 10D11 10D1E 10D03( 10D[0-3][0-9A-F])+') { @($script:chosenW) } else { @('hello, then a longer word than the typed one, after Up arrow and Enter') } }
  Cell6 '8' 'word, space, full stop, digits' { $doc.Content } { On-Kb; K6 'kitab .123' } @("$kit 0020 06D4 10D31 10D32 10D33") $null { param($e) $l = @($e | Where-Object { $_.c -eq '10D01' })[0]; $d = @($e | Where-Object { $_.c -eq '06D4' })[0]; $n = @($e | Where-Object { $_.c -match '^10D3[123]$' }); if ($l -and $d -and $n.Count -eq 3 -and $d.x -lt $l.x -and $n[2].x -lt $d.x -and $n[0].x -lt $n[1].x -and $n[1].x -lt $n[2].x) { 'ok' } else { 'full stop or digits in the wrong place' } }
  Cell6 '9' 'table cell' { $script:tc = $doc.Tables.Add($doc.Range(0, 0), 2, 2).Cell(1, 1); $tc.Select(); $x.Selection.Collapse(1); $doc.UndoClear(); $tc.Range } { On-Kb; K6 'kitab ' } @("$kit 0020") { $script:tc.Range }
  Cell6 '10' 'text box' { $script:sh6 = $doc.Shapes.AddTextbox(1, 100, 90, 300, 60); $sh6.TextFrame.TextRange.Select(); $x.Selection.Collapse(1); $doc.UndoClear(); $sh6.TextFrame.TextRange } { On-Kb; K6 'kitab ' } @("$kit 0020") { $script:sh6.TextFrame.TextRange }
  Cell6 '11' 'header' { $x.ActiveWindow.View.Type = 3; $x.ActiveWindow.ActivePane.View.SeekView = 9; Start-Sleep -Milliseconds 500; $doc.UndoClear(); $doc.Sections.Item(1).Headers.Item(1).Range } { On-Kb; K6 'kitab ' } @("$kit 0020") { $doc.Sections.Item(1).Headers.Item(1).Range }
  Cell6 '12' 'typed, saved, closed, opened again' { $doc.Content } { On-Kb; K6 'kitab ' } @("$kit 0020") { $p = Join-Path $env:TEMP "word-trial-12-$(Get-Random).docx"; $script:doc.SaveAs2([string]$p, 16); $script:doc.Close([ref]0); Start-Sleep -Milliseconds 600; $script:doc = $x.Documents.Open([string]$p, $false, $true, $false); Start-Sleep -Milliseconds 900; $x.ActiveWindow.View.Zoom.Percentage = 150; [void](Front); Start-Sleep -Milliseconds 600; $script:doc.Content }
  Say "RESULT WORD TRIALS | right $($script:good) of $($script:total); could not be made $($script:notMade)"
} finally {
  if (-not $KeepWord) { try { if ($script:doc) { $script:doc.Saved = $true; $script:doc.Close([ref]0) }; $x.Quit() } catch {} ; Get-Process WINWORD -ErrorAction SilentlyContinue | Stop-Process -Force }
}
