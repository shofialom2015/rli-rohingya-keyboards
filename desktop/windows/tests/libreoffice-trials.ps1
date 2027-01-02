# LibreOffice trials on a test machine. The keyboard is installed from Setup, LibreOffice from The Document
# Foundation's own download (its signature is checked), and every letter is a real key press. The same keys are typed
# in Notepad first: what Notepad holds is the reference, and Writer, Calc and Impress must store the same. Beside every
# Rohingya case the same keys are typed with Windows' own Arabic keyboard. After each trial LibreOffice itself is asked
# what it stored (text, fonts, languages, direction, cursor places) and which fonts it really draws with.
# -Fresh: only the freshly started LibreOffice, with every window change and the keyboard's own record.
param([string]$Setup, [int]$Runs = 5, [switch]$Fresh, [string]$Helper = (Join-Path $PSScriptRoot 'libreoffice-helper.py'))
$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'
function Say([string]$s) { Write-Host $s }
Add-Type -ReferencedAssemblies System.Drawing, System.Windows.Forms -TypeDefinition @'
using System; using System.Drawing; using System.Drawing.Imaging; using System.Runtime.InteropServices; using System.Text; using System.Text.RegularExpressions;
public static class Keys7 {
  [StructLayout(LayoutKind.Sequential)] struct KI { public ushort vk, scan; public uint flags, time; public IntPtr extra; }
  [StructLayout(LayoutKind.Explicit, Size = 40)] struct INPUT { [FieldOffset(0)] public uint type; [FieldOffset(8)] public KI ki; }
  [StructLayout(LayoutKind.Sequential)] struct RECT { public int l, t, r, b; }
  [DllImport("user32.dll", SetLastError = true)] static extern uint SendInput(uint n, INPUT[] a, int size);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] static extern bool BringWindowToTop(IntPtr h);
  [StructLayout(LayoutKind.Sequential)] struct GUI { public int size; public uint flags; public IntPtr active, focus, capture, menu, move, caret; public RECT box; }
  [DllImport("user32.dll")] static extern bool GetGUIThreadInfo(uint thread, ref GUI g);
  // the window that receives the keys in the program in front; empty when none does
  public static string Focus() {
    var g = new GUI(); g.size = Marshal.SizeOf(typeof(GUI)); uint pid;
    if (!GetGUIThreadInfo(GetWindowThreadProcessId(GetForegroundWindow(), out pid), ref g) || g.focus == IntPtr.Zero) return "";
    var c = new StringBuilder(100); GetClassNameW(g.focus, c, 100); return c + " " + g.focus.ToInt64().ToString("X");
  }
  [DllImport("user32.dll")] static extern bool ShowWindow(IntPtr h, int how);
  [DllImport("user32.dll")] static extern uint GetWindowThreadProcessId(IntPtr h, out uint pid);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetWindowTextW(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassNameW(IntPtr h, StringBuilder s, int n);
  [DllImport("user32.dll")] static extern bool AttachThreadInput(uint a, uint b, bool on);
  [DllImport("user32.dll")] static extern bool GetWindowRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] static extern bool IsWindowVisible(IntPtr h);
  [DllImport("user32.dll")] static extern bool EnumWindows(EnumProc f, IntPtr l);
  [DllImport("kernel32.dll")] static extern uint GetCurrentThreadId();
  delegate bool EnumProc(IntPtr h, IntPtr l);
  static void One(ushort vk, bool up) { var a = new INPUT[1]; a[0].type = 1; a[0].ki.vk = vk; a[0].ki.flags = (up ? 2u : 0u) | ((vk == 0x5B || vk == 0xA5 || vk == 0x23 || vk == 0x24 || vk == 0x2E) ? 1u : 0u); SendInput(1, a, 40); }
  // one key with the keys held while it is pressed
  public static void Chord(ushort[] held, ushort vk) { foreach (var m in held) One(m, false); One(vk, false); System.Threading.Thread.Sleep(30); One(vk, true); for (int i = held.Length - 1; i >= 0; i--) One(held[i], true); }
  static string Describe(IntPtr h) { var t = new StringBuilder(300); var c = new StringBuilder(100); GetWindowTextW(h, t, 300); GetClassNameW(h, c, 100); uint pid; GetWindowThreadProcessId(h, out pid); return "class [" + c + "] title [" + t + "] process " + pid; }
  public static string Front() { return Describe(GetForegroundWindow()); }
  public static bool ToFront(IntPtr h) {
    if (GetForegroundWindow() == h) return true;
    uint pid; uint theirs = GetWindowThreadProcessId(GetForegroundWindow(), out pid), mine = GetCurrentThreadId();
    // An Alt press lets this program ask for the front. A second key inside it (0xE8, no meaning) keeps the press from
    // opening a menu bar: LibreOffice's menu then took the keys that followed.
    One(0x12, false); One(0xE8, false); One(0xE8, true); One(0x12, true);
    if (theirs != 0 && theirs != mine) AttachThreadInput(mine, theirs, true);
    ShowWindow(h, 3); BringWindowToTop(h); SetForegroundWindow(h);
    if (theirs != 0 && theirs != mine) AttachThreadInput(mine, theirs, false);
    System.Threading.Thread.Sleep(500);
    return GetForegroundWindow() == h;
  }
  // the visible window of one of these programs whose title fits
  public static IntPtr Find(uint[] pids, string titlePattern) {
    IntPtr found = IntPtr.Zero; var rx = new Regex(titlePattern);
    EnumWindows((h, l) => { uint p; GetWindowThreadProcessId(h, out p); if (Array.IndexOf(pids, p) >= 0 && IsWindowVisible(h)) { var t = new StringBuilder(300); GetWindowTextW(h, t, 300); if (rx.IsMatch(t.ToString())) { found = h; return false; } } return true; }, IntPtr.Zero);
    return found;
  }
  // which window is in front, noted each time it changes, with the same clock as the keyboard's record
  static volatile bool watching; static StringBuilder seen;
  public static void Watch() {
    seen = new StringBuilder(); watching = true;
    var t = new System.Threading.Thread(() => { IntPtr last = new IntPtr(-1); while (watching) { var h = GetForegroundWindow(); if (h != last) { last = h; uint pid; GetWindowThreadProcessId(h, out pid); var c = new StringBuilder(60); GetClassNameW(h, c, 60); lock (seen) seen.Append("(" + unchecked((uint)Environment.TickCount) + " " + h.ToInt64() + " " + c + " pid " + pid + ") "); } System.Threading.Thread.Sleep(5); } });
    t.IsBackground = true; t.Start();
  }
  public static string Watched() { watching = false; lock (seen) return seen.ToString(); }
  public static string WindowsOf(uint[] pids) { var o = new StringBuilder(); EnumWindows((h, l) => { uint p; GetWindowThreadProcessId(h, out p); if (Array.IndexOf(pids, p) >= 0 && IsWindowVisible(h)) o.Append("{" + Describe(h) + "} "); return true; }, IntPtr.Zero); return o.ToString(); }
  public static string ScreenSize() { var b = System.Windows.Forms.Screen.PrimaryScreen.Bounds; return b.Width + " x " + b.Height; }
  // the window in front, as JPEG text for the log
  public static string ShotText() {
    var b = System.Windows.Forms.Screen.PrimaryScreen.Bounds; RECT r; var area = b;
    if (GetWindowRect(GetForegroundWindow(), out r)) { var w = Rectangle.Intersect(b, Rectangle.FromLTRB(r.l, r.t, r.r, r.b)); if (w.Width > 200 && w.Height > 200) area = w; }
    using (var bmp = new Bitmap(area.Width, area.Height)) { using (var g = Graphics.FromImage(bmp)) g.CopyFromScreen(area.X, area.Y, 0, 0, area.Size);
      using (var m = new System.IO.MemoryStream()) { var enc = Array.Find(ImageCodecInfo.GetImageEncoders(), e => e.MimeType == "image/jpeg"); var ps = new EncoderParameters(1); ps.Param[0] = new EncoderParameter(System.Drawing.Imaging.Encoder.Quality, 60L); bmp.Save(m, enc, ps); return Convert.ToBase64String(m.ToArray()); } }
  }
}
'@

function CodePoints([string]$t) { $o = @(); for ($i = 0; $i -lt $t.Length; $i++) { if ([char]::IsHighSurrogate($t[$i]) -and $i + 1 -lt $t.Length) { $o += '{0:X}' -f [char]::ConvertToUtf32($t, $i); $i++ } else { $o += '{0:X4}' -f [int]$t[$i] } }; $o -join ' ' }
function Pic($name) { Say "PICTURE $name begins"; Say ([Keys7]::ShotText()); Say "PICTURE $name ends" }
function K([string]$t, $ms = 170) { foreach ($c in $t.ToCharArray()) { $v = switch ([string]$c) { ' ' { 0x20 } '.' { 0xBE } default { [int][char]([string]$c).ToUpper() } }; [Keys7]::Chord([uint16[]]@(), [uint16]$v); Start-Sleep -Milliseconds $ms } }
function Key([uint16]$vk, $ms = 300) { [Keys7]::Chord([uint16[]]@(), $vk); Start-Sleep -Milliseconds $ms }
function Held([uint16]$held, [uint16]$vk, $ms = 300) { [Keys7]::Chord([uint16[]]@($held), $vk); Start-Sleep -Milliseconds $ms }
function Toggle { [Keys7]::Chord([uint16[]]@(0x5B), [uint16]0x20); Start-Sleep -Milliseconds 1500 }
Say "screen $([Keys7]::ScreenSize())"

# ---------------- the keyboard
if ($Setup) {
  $p = Start-Process (Resolve-Path $Setup).Path -ArgumentList '/S' -PassThru -Wait
  Say "keyboard Setup: exit $($p.ExitCode), file sha256 $((Get-FileHash $Setup -Algorithm SHA256).Hash.ToLower())"
  Start-Sleep -Seconds 5
}
Say "language list: $((Get-WinUserLanguageList | ForEach-Object { $_.LanguageTag + ' ' + ($_.InputMethodTips -join ',') }) -join ' ; ')"
Say "fonts of the keyboard in Windows: $((Get-ChildItem "$env:WINDIR\Fonts", "$env:LOCALAPPDATA\Microsoft\Windows\Fonts" -Filter 'RLISans*' -ErrorAction SilentlyContinue | ForEach-Object { $_.FullName }) -join ' ; ')"
# a build with the recorder writes times and counts (never text) into this file; a release build has no recorder
$recDir = Join-Path $env:LOCALAPPDATA 'RLI Rohingya Phonetic'; $recFile = Join-Path $recDir 'trace.txt'
New-Item -ItemType Directory -Force $recDir | Out-Null; Set-Content (Join-Path $recDir 'trace-on') 'on'
function RecCount { if (Test-Path $recFile) { @(Get-Content $recFile).Count } else { 0 } }
function RecTimed($n) { if (Test-Path $recFile) { @(Get-Content $recFile | Select-Object -Skip $n | Where-Object { $_ -notmatch ' (text|read\d*|key|test) ' } | Select-Object -First 90) -join '; ' } else { 'no record file' } }
function RecSince($n) { if (Test-Path $recFile) { $l = @(Get-Content $recFile | Select-Object -Skip $n | ForEach-Object { ($_ -split ' ', 2)[1] }); if ($l.Count -gt 90) { $l = $l[0..89] }; $l -join '; ' } else { 'no record file' } }

# ---------------- LibreOffice
$base = 'https://download.documentfoundation.org/libreoffice/stable/'
$versions = @([regex]::Matches((Invoke-WebRequest $base -UseBasicParsing).Content, 'href="(\d+\.\d+\.\d+)/"') | ForEach-Object { $_.Groups[1].Value } | Sort-Object { [version]$_ } -Unique)
if (-not $versions) { throw 'no version found on the download page of LibreOffice' }
$version = $versions[-1]
$folder = "$base$version/win/x86_64/"
$file = @([regex]::Matches((Invoke-WebRequest $folder -UseBasicParsing).Content, 'href="(LibreOffice_[\d.]+_Win_x86-64\.msi)"') | ForEach-Object { $_.Groups[1].Value })[0]
if (-not $file) { throw "no installer found in $folder" }
$msi = Join-Path $env:TEMP $file
Invoke-WebRequest "$folder$file" -OutFile $msi -UseBasicParsing
$sig = Get-AuthenticodeSignature $msi
Say "LibreOffice installer $file | versions offered: $($versions -join ', ') | signature $($sig.Status) | signer $($sig.SignerCertificate.Subject) | sha256 $((Get-FileHash $msi -Algorithm SHA256).Hash.ToLower())"
if ($sig.Status -ne 'Valid' -or $sig.SignerCertificate.Subject -notmatch 'The Document Foundation') { throw 'the installer of LibreOffice is not signed by The Document Foundation' }
$p = Start-Process msiexec -ArgumentList '/i', "`"$msi`"", '/qn', '/norestart' -PassThru -Wait
Say "LibreOffice install: exit $($p.ExitCode)"
$program = Join-Path $env:ProgramFiles 'LibreOffice\program'
$python = Join-Path $program 'python.exe'
if (-not (Test-Path $python)) { throw "LibreOffice is not in $program" }
Start-Process (Join-Path $program 'soffice.exe') -ArgumentList '--norestore', '--nologo', '--accept=socket,host=localhost,port=2002;urp;'
Start-Sleep -Seconds 20
# one question to LibreOffice; the answer comes back as lines
function LO { $old = $ErrorActionPreference; $ErrorActionPreference = 'Continue'; try { @(& $python $Helper @args 2>&1 | ForEach-Object { [string]$_ }) } finally { $ErrorActionPreference = $old } }
foreach ($l in (LO setup)) { Say $l }
function OfficeIds { [uint32[]]@(Get-Process soffice.bin, soffice -ErrorAction SilentlyContinue | ForEach-Object { $_.Id }) }
function OfficeFront($title) {
  foreach ($try in 1..6) {
    $h = [Keys7]::Find((OfficeIds), $title)
    if ($h -ne [IntPtr]::Zero -and [Keys7]::ToFront($h)) {
      foreach ($wait in 1..15) { $script:focus = [Keys7]::Focus(); if ($script:focus) { return }; Start-Sleep -Milliseconds 200 }
      throw "the window of LibreOffice ($title) is in front for 3 seconds and no part of it takes the keys"
    }
    Start-Sleep -Milliseconds 700
  }
  throw "the window of LibreOffice ($title) is not in front; its windows: $([Keys7]::WindowsOf((OfficeIds)))"
}

# ---------------- Notepad: the reference
$note = Start-Process notepad -PassThru; Start-Sleep -Seconds 4
function NoteFront { $h = (Get-Process -Id $note.Id).MainWindowHandle; if (-not [Keys7]::ToFront([IntPtr]$h)) { throw "Notepad is not in front: $([Keys7]::Front())" } }
function NoteClear { NoteFront; Held 0x11 0x41 150; Key 0x2E 200 }
function NoteRead { [System.Windows.Forms.Clipboard]::Clear(); Held 0x11 0x41 200; Held 0x11 0x43 400; $t = [string][System.Windows.Forms.Clipboard]::GetText(); Key 0x23 100; (CodePoints $t) -replace '000D 000A', '/' }

# ---------------- which keyboard is on. Windows+Space goes round the keyboards of the machine in one fixed order; the
# order is found once in Notepad by what the key K writes, and from then on the script counts its own presses.
function NoteKeyboard { NoteClear; K 'k'; $g = NoteRead; NoteClear; $script:lastKey = $g; if ($g -match '10D11') { 'rohingya' } elseif ($g -match '^00[46]B$') { 'english' } elseif ($g -eq '') { 'nothing' } else { 'arabic' } }
$script:round = @(); $script:at = 0
function FindRound {
  $seen = @()
  foreach ($i in 1..5) { $k = NoteKeyboard; Say "   Windows+Space pressed $($i - 1) times: the key K writes [$($script:lastKey)] = $k"; if ($seen.Count -and $k -eq $seen[0]) { break }; $seen += $k; Toggle; Start-Sleep -Milliseconds 1000 }
  $script:round = $seen; $script:at = 0
  Say "keyboards of the machine in the order of Windows+Space: $($seen -join ', ')"
}
function FindPlace { $k = NoteKeyboard; $i = [array]::IndexOf($script:round, $k); if ($i -lt 0) { FindRound } else { $script:at = $i } }
function Sw($want) {
  if ($script:round -notcontains $want) { throw "NOT MADE: the machine has no $want keyboard" }
  while ($script:round[$script:at] -ne $want) { Toggle; $script:at = ($script:at + 1) % $script:round.Count }
}
FindRound
if ($script:round -notcontains 'rohingya') { throw 'the Rohingya keyboard did not come on in Notepad' }

# ---------------- the places typed in
$places = [ordered]@{
  writer     = @{ begin = { LO new writer | Out-Null; Start-Sleep -Milliseconds 900; OfficeFront 'Writer' }; finish = { } }
  calc       = @{ begin = { LO new calc | Out-Null; Start-Sleep -Milliseconds 900; OfficeFront 'Calc' }; finish = { Key 0x0D 500 } }
  'calc-F2'  = @{ begin = { LO new calc | Out-Null; Start-Sleep -Milliseconds 900; OfficeFront 'Calc'; Key 0x71 500 }; finish = { Key 0x0D 500 } }
  impress    = @{ begin = { LO new impress | Out-Null; Start-Sleep -Milliseconds 1200; OfficeFront 'Impress'; Key 0x0D 700 }; finish = { Key 0x1B 500 } }
}
# the cases: the same keys for the reference and for every place
$cases = [ordered]@{
  'R1 Rohingya: one word'                   = { Sw 'rohingya'; K 'kitab ' }
  'R2 Rohingya: two words'                  = { Sw 'rohingya'; K 'kitab salam ' }
  'R3 Rohingya word, then English word'     = { Sw 'rohingya'; K 'kitab '; Sw 'english'; K 'hello ' }
  'R4 English word, then Rohingya word'     = { Sw 'english'; K 'hello '; Sw 'rohingya'; K 'kitab ' }
  'R5 Rohingya word, then digits 1 2 3'     = { Sw 'rohingya'; K 'kitab 123 ' }
  'R6 Rohingya letter, vowel, Shift+F mark' = { Sw 'rohingya'; K 'ka'; Held 0x10 0x46; K ' ' }
  'R7 Rohingya: word, Enter, word'          = { Sw 'rohingya'; K 'kitab'; Key 0x0D; K 'salam ' }
  'R8 Rohingya: wrong letter, Backspace'    = { Sw 'rohingya'; K 'kitas'; Key 0x08; K 'b ' }
  'R9 Rohingya: letters, Home, letter'      = { Sw 'rohingya'; K 'ki'; Key 0x24; K 'b ' }
  'A1 Arabic: one word'                     = { Sw 'arabic'; K 'kitab ' }
  'A3 Arabic word, then English word'       = { Sw 'arabic'; K 'kitab '; Sw 'english'; K 'hello ' }
  'A5 Arabic word, then digits 1 2 3'       = { Sw 'arabic'; K 'kitab 123 ' }
}
# LibreOffice makes the first letter of a sentence a capital by itself; that is not counted as a difference
function Same($a, $b) { (($a -replace '\b0048\b', '0068') -replace '\s+', ' ').Trim() -eq (($b -replace '\b0048\b', '0068') -replace '\s+', ' ').Trim() }

$reference = @{}; $script:total = 0; $script:good = 0; $script:notMade = 0
# the reference in Notepad, then every place, for the cases whose name begins with this letter
function RunCases($letter) {
 foreach ($name in @($cases.Keys | Where-Object { $_ -like "$letter*" })) {
  try { NoteClear; & $cases[$name]; $reference[$name] = NoteRead; Say "REFERENCE $name | Notepad holds [$($reference[$name])]" }
  catch { Say "REFERENCE $name | NOT MADE | $($_.Exception.Message)"; FindPlace }
 }
 Pic "notepad-reference-$letter"
 foreach ($place in $places.Keys) {
  $kind = ($place -split '-')[0]
  foreach ($name in @($cases.Keys | Where-Object { $_ -like "$letter*" })) {
    if ($name -like 'R7*' -and $kind -ne 'writer') { continue }
    if ($place -eq 'calc-F2' -and $name -notmatch '^(R1|R5|R9|A1)') { continue }
    # On a cell that was not opened with F2, Home ends the entry and moves to column A: the case has no meaning there.
    if ($place -eq 'calc' -and $name -like 'R9*') { continue }
    $id = ($name -split ' ')[0]
    if (-not $reference.ContainsKey($name)) { Say "RESULT $place $name | NOT MADE | no reference"; continue }
    $good = 0
    foreach ($r in 1..$Runs) {
      $script:total++
      try {
        $c0 = RecCount
        & $places[$place].begin
        & $cases[$name]
        if ($r -eq 1) { Start-Sleep -Milliseconds 400; Pic "$place-$id" }
        $after = [Keys7]::Focus()
        & $places[$place].finish
        $lines = LO read
        $got = (@($lines | Where-Object { $_ -like 'STORED*' } | ForEach-Object { $_.Substring(6).Trim() }) -join ' / ')
        $ok = Same $got $reference[$name]
        if ($ok) { $good++; $script:good++ }
        Say "RESULT $place $name run $r | $(if ($ok) { 'PASS' } else { 'FAIL' }) | stored [$got]$(if (-not $ok) { " reference [$($reference[$name])]" })"
        if ($r -eq 1 -or -not $ok) { foreach ($l in @($lines | Where-Object { $_ -notlike 'STORED*' })) { Say "   $place $id run $r | $l" } }
        if ($r -eq 1) { Say "   $place $id run $r | $((LO fonts) -join ' ')" }
        if (-not $ok) { Say "   keys went to [$($script:focus)] at the start, [$after] at the end | in front: $([Keys7]::Front())"; Say "   record $place $id run $r | $(RecSince $c0)"; FindPlace }
      } catch {
        $script:notMade++
        Say "RESULT $place $name run $r | NOT MADE | $($_.Exception.Message) | in front: $([Keys7]::Front())"
        if ($r -eq 1) { Pic "$place-$id-not-made" }
        try { Key 0x1B 300; FindPlace } catch { Say "   keyboard place not found again: $($_.Exception.Message)" }
      }
    }
    Say "RESULT SUM $place $name | $good of $Runs right"
  }
  try { FindPlace } catch { Say "   keyboard place not found again: $($_.Exception.Message)" }
 }
}
# LibreOffice is asked to close without waiting for its answer (the answer never comes once it has closed: run
# 53205459799 stopped there), and what is left of it after a moment is ended
function QuitOffice {
  Start-Process $python -ArgumentList "`"$Helper`"", 'quit' -WindowStyle Hidden
  Start-Sleep -Seconds 8
  Get-Process soffice.bin, soffice, python -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
  Start-Sleep -Seconds 2
}
function StartOffice { Start-Process (Join-Path $program 'soffice.exe') -ArgumentList '--norestore', '--nologo', '--accept=socket,host=localhost,port=2002;urp;'; Start-Sleep -Seconds 15 }

# LibreOffice freshly started: from which key on does a keyboard write its own letters? K is pressed eight times, one
# second apart. Three ways a person comes to it, the same for Rohingya and for Windows' own Arabic keyboard.
function FreshStart($keyboard, $letter) {
  foreach ($way in 'Start Center in front, then Ctrl+N', 'document made after the keyboard was switched on', 'document open, keyboard switched on in Notepad', 'document open, keyboard switched on in it') {
    foreach ($r in 1..3) {
      try {
        QuitOffice; FindPlace; Sw 'english'; StartOffice
        $c0 = RecCount; [Keys7]::Watch()
        if ($way -like 'document open*') { LO new writer | Out-Null; Start-Sleep -Milliseconds 900; OfficeFront 'Writer' }
        if ($way -notlike '*in it') { NoteFront; Sw $keyboard }
        if ($way -like 'Start Center*') { OfficeFront '^LibreOffice$'; Start-Sleep -Milliseconds 800; Held 0x11 0x4E 4000 }
        if ($way -like 'document made*') { LO new writer | Out-Null; Start-Sleep -Milliseconds 900 }
        OfficeFront 'Writer'
        if ($way -like '*in it') { Sw $keyboard }
        foreach ($i in 1..8) { K 'k' 1000 }
        $got = (@((LO read) | Where-Object { $_ -like 'STORED*' } | ForEach-Object { $_.Substring(6).Trim() }) -join ' / ')
        $right = @($got -split ' ' | Where-Object { $_ -eq $letter }).Count
        Say "FRESH START $keyboard | $way | run $r | $right of 8 | stored [$got]"
        Say "   windows in front | $([Keys7]::Watched())"
        Say "   record | $(RecTimed $c0)"
        NoteFront; OfficeFront 'Writer'; Key 0x23; K ' '; foreach ($i in 1..4) { K 'k' 300 }
        Say "   after going to Notepad and back: [$((@((LO read) | Where-Object { $_ -like 'STORED*' } | ForEach-Object { $_.Substring(6).Trim() }) -join ' / '))]"
      } catch { Say "FRESH START $keyboard | $way | run $r | NOT MADE | $($_.Exception.Message)" }
    }
  }
  try { FindPlace } catch { Say "   keyboard place not found again: $($_.Exception.Message)" }
}
if (-not $Fresh) { RunCases 'R' }
FreshStart 'rohingya' '10D11'
# Windows' own Arabic keyboard is added only now, so that the Rohingya cases ran on the machine as Setup leaves it
try {
  Sw 'english'
  $list = Get-WinUserLanguageList
  if (-not ($list | Where-Object { $_.LanguageTag -like 'ar*' })) { $list.Add('ar-SA'); Set-WinUserLanguageList $list -Force -WarningAction SilentlyContinue }
  Start-Sleep -Seconds 5
  Say "language list with Arabic: $((Get-WinUserLanguageList | ForEach-Object { $_.LanguageTag + ' ' + ($_.InputMethodTips -join ',') }) -join ' ; ')"
  FindRound
  if (-not $Fresh) { RunCases 'A' }
  FreshStart 'arabic' '0646'
} catch { Say "ARABIC CASES: NOT MADE ($($_.Exception.Message))" }
if ($Fresh) { QuitOffice; Say 'RESULT FRESH START: made'; exit 0 }

# ---------------- the same words put in by LibreOffice itself, no keyboard involved: what LibreOffice alone does with them
$kit = '10D11 10D1E 10D03 10D1D 10D01 10D22'; $sal = '10D0F 10D1D 10D13 10D1D 10D14'
$given = [ordered]@{
  'rohingya-words'  = "$kit 20 $sal"
  'rohingya-digits' = "$kit 20 10D31 10D32 10D33"
  'rohingya-marks'  = '10D11 10D27 10D1D 10D24 10D03 10D1E 10D25'
  'arabic-words'    = '643 62A 627 628 20 633 644 627 645'
  'arabic-digits'   = '643 62A 627 628 20 661 662 663'
}
foreach ($kind in 'writer', 'calc', 'impress') {
  foreach ($g in $given.Keys) {
    try {
      LO new $kind | Out-Null; Start-Sleep -Milliseconds 900
      LO put $given[$g] | Out-Null
      OfficeFront ($kind.Substring(0, 1).ToUpper() + $kind.Substring(1)); Start-Sleep -Milliseconds 600
      foreach ($l in (LO read)) { Say "GIVEN $kind $g | $l" }
      Say "GIVEN $kind $g | $((LO fonts) -join ' ')"
      Pic "given-$kind-$g"
      if ($g -like 'rohingya*') {
        foreach ($l in (LO font 'RLI Sans')) { Say "GIVEN $kind $g | $l" }
        Say "GIVEN $kind $g | with the font picked: $((LO fonts) -join ' ')"
        Start-Sleep -Milliseconds 600; Pic "given-$kind-$g-font-picked"
      }
    } catch { Say "GIVEN $kind $g | NOT MADE | $($_.Exception.Message)" }
  }
}

# ---------------- the font LibreOffice falls back to, and whether its own replacement table (Tools, Options, Fonts)
# turns that into the keyboard's font. The table is read when LibreOffice starts, so it is started again.
try {
  foreach ($l in (LO fontorder 'RLI Sans,Sans Serif Collection,Arial')) { Say $l }
  foreach ($l in (LO replace 'Sans Serif Collection = RLI Sans')) { Say "ROUTE replacement table | $l" }
  QuitOffice
  StartOffice
  foreach ($kind in 'writer', 'calc', 'impress') {
    LO new $kind | Out-Null; Start-Sleep -Milliseconds 900
    LO put "$kit 20 $sal 20 10D31 10D32" | Out-Null
    OfficeFront ($kind.Substring(0, 1).ToUpper() + $kind.Substring(1)); Start-Sleep -Milliseconds 600
    Say "ROUTE replacement table | $kind | $((LO fonts) -join ' ')"
    Pic "route-replacement-$kind"
  }
} catch { Say "ROUTE replacement table | NOT MADE | $($_.Exception.Message)" }
QuitOffice
Get-Process notepad -ErrorAction SilentlyContinue | Stop-Process -Force
Say "RESULT LIBREOFFICE TRIALS | right $($script:good) of $($script:total); could not be made $($script:notMade)"
