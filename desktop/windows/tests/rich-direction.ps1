# The two formatted boxes of Windows (RichEdit20W, the older one, and RICHEDIT50W), without the keyboard: where does
# each letter of a Rohingya word stand, as the box itself reports it, before and after the box is told to order text
# by the Unicode rules (EM_SETBIDIOPTIONS, BOE_UNICODEBIDI)? Right to left means falling places. An Arabic word and an
# English word are read the same way, so that a change for them would be seen. Measuring only.
param([string]$Font)
$ErrorActionPreference = 'Stop'
Add-Type -ReferencedAssemblies System.Windows.Forms, System.Drawing -TypeDefinition @'
using System; using System.Drawing; using System.Drawing.Imaging; using System.Runtime.InteropServices; using System.Text; using System.Windows.Forms;
public static class Rich {
  [DllImport("kernel32.dll", CharSet = CharSet.Unicode)] static extern IntPtr LoadLibraryW(string n);
  [DllImport("gdi32.dll", CharSet = CharSet.Unicode)] static extern int AddFontResourceExW(string f, uint fl, IntPtr r);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr CreateWindowExW(uint ex, string c, string t, uint s, int x, int y, int w, int h, IntPtr p, IntPtr m, IntPtr i, IntPtr l);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern bool SetWindowTextW(IntPtr h, string t);
  [DllImport("user32.dll")] static extern IntPtr SendMessageW(IntPtr h, uint m, IntPtr w, IntPtr l);
  [DllImport("user32.dll")] static extern IntPtr SendMessageW(IntPtr h, uint m, ref Point w, IntPtr l);
  [DllImport("user32.dll")] static extern IntPtr SendMessageW(IntPtr h, uint m, IntPtr w, ref Bidi l);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr SendMessageW(IntPtr h, uint m, IntPtr w, ref CF l);
  [DllImport("user32.dll")] static extern bool DestroyWindow(IntPtr h);
  [StructLayout(LayoutKind.Sequential)] struct Bidi { public uint size; public ushort mask, effects; }
  [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode, Pack = 4)] struct CF { public uint size, mask, effects; public int height, offset; public uint color; public byte charset, pitch; [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string face; }
  [StructLayout(LayoutKind.Sequential)] struct PF { public uint size, mask; public ushort numbering, effects; public int start, right, offset; public ushort align; public short tabs; [MarshalAs(UnmanagedType.ByValArray, SizeConst = 32)] public int[] stops; public int before, after, spacing; public short style; public byte rule, outline; public ushort shadow, shadowStyle, nstart, nstyle, ntab, bspace, bwidth, borders; }
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr SendMessageW(IntPtr h, uint m, IntPtr w, ref PF l);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern IntPtr SendMessageW(IntPtr h, uint m, IntPtr w, string l);
  static Form f;
  public static string Begin(string font) {
    LoadLibraryW("riched20.dll"); LoadLibraryW("msftedit.dll"); int n = AddFontResourceExW(font, 0x10, IntPtr.Zero);
    f = new Form(); f.Text = "rich"; f.StartPosition = FormStartPosition.Manual; f.Left = 40; f.Top = 40; f.Width = 700; f.Height = 220; f.TopMost = true; f.Show(); Application.DoEvents();
    return "fonts added from the file: " + n;
  }
  public static string One(string cls, string face, string text, int effects, bool textLater, string pic, int step) {
    IntPtr h = CreateWindowExW(0, cls, "", 0x50000004, 10, 10, 640, 120, f.Handle, IntPtr.Zero, IntPtr.Zero, IntPtr.Zero);
    if (h == IntPtr.Zero) return "the box could not be made, error " + Marshal.GetLastWin32Error();
    var c = new CF(); c.size = (uint)Marshal.SizeOf(typeof(CF)); c.mask = 0xA0000000; c.height = 480; c.face = face;   // face and size
    if (textLater) SendMessageW(h, 0x444, IntPtr.Zero, ref c); else { SetWindowTextW(h, text); SendMessageW(h, 0x444, (IntPtr)4, ref c); }
    var b = new Bidi(); b.size = 8; string said = "";
    if (effects != 0) { b.mask = (ushort)effects; b.effects = (ushort)effects; SendMessageW(h, 0x400 + 200, IntPtr.Zero, ref b);
      b.mask = 0x20; b.effects = 0x20; SendMessageW(h, 0x400 + 200, IntPtr.Zero, ref b); }
    // step 1: the paragraph is set right to left (as the box's own command does), then the text comes in;
    // step 2: a right-to-left mark goes in and out before the text (experiment only); step 3: both;
    // step 4 with 1: the paragraph goes back to left to right before the text comes in; step 8: the text is there already
    // and the same is done to its paragraph afterwards
    if ((step & 1) != 0) { var q = new PF(); q.size = (uint)Marshal.SizeOf(typeof(PF)); q.mask = 0x10000; q.effects = 1; q.stops = new int[32]; SendMessageW(h, 0x447, IntPtr.Zero, ref q); if ((step & 4) != 0) { q.effects = 0; SendMessageW(h, 0x447, IntPtr.Zero, ref q); } }
    if ((step & 2) != 0) { SendMessageW(h, 0xC2, IntPtr.Zero, "\u200F"); SendMessageW(h, 0xB1, IntPtr.Zero, (IntPtr)(-1)); SendMessageW(h, 0xC2, IntPtr.Zero, ""); }
    if ((step & 8) != 0) { var q = new PF(); q.size = (uint)Marshal.SizeOf(typeof(PF)); q.mask = 0x10000; q.stops = new int[32]; SetWindowTextW(h, text); SendMessageW(h, 0x444, (IntPtr)4, ref c); q.effects = 1; SendMessageW(h, 0x447, IntPtr.Zero, ref q); q.effects = 0; SendMessageW(h, 0x447, IntPtr.Zero, ref q); }
    else if (step != 0) { SendMessageW(h, 0xC2, IntPtr.Zero, text); SendMessageW(h, 0x444, (IntPtr)4, ref c); }
    else if (textLater) { SetWindowTextW(h, text); SendMessageW(h, 0x444, (IntPtr)4, ref c); }
    var g = new Bidi(); g.size = 8; SendMessageW(h, 0x400 + 201, IntPtr.Zero, ref g); said = "box options now 0x" + g.effects.ToString("X");
    Application.DoEvents(); System.Threading.Thread.Sleep(150); Application.DoEvents();
    var o = new StringBuilder(); int first = 0, last = 0; bool any = false;
    for (int i = 0; i < text.Length; i++) { if (char.IsLowSurrogate(text[i])) continue; var p = new Point(-1, -1); SendMessageW(h, 0xD6, ref p, (IntPtr)i); o.Append(char.ConvertToUtf32(text, i).ToString("X4") + "@" + p.X + " "); if (!any) { first = p.X; any = true; } last = p.X; }
    if (pic != null) using (var bmp = new Bitmap(640, 90)) { using (var q = Graphics.FromImage(bmp)) q.CopyFromScreen(f.PointToScreen(new Point(10, 10)), Point.Empty, bmp.Size); using (var m = new System.IO.MemoryStream()) { bmp.Save(m, ImageFormat.Png); Console.WriteLine("PICTURE " + pic + " begins\n" + Convert.ToBase64String(m.ToArray()) + "\nPICTURE " + pic + " ends"); } }
    DestroyWindow(h);
    return (first > last ? "RIGHT TO LEFT" : "LEFT TO RIGHT") + " | " + o + "| " + said;
  }
}
'@
function Word([int[]]$c) { -join ($c | ForEach-Object { [char]::ConvertFromUtf32($_) }) }
Write-Host "RICH | Windows $([Environment]::OSVersion.Version) $env:PROCESSOR_ARCHITECTURE | $([Rich]::Begin((Resolve-Path $Font).Path))"
$texts = [ordered]@{ Rohingya = (Word @(0x10D11, 0x10D1E, 0x10D03, 0x10D1D, 0x10D01)); Arabic = (Word @(0x643, 0x62A, 0x627, 0x628)); English = 'kitab'; 'English then Rohingya' = ('ab ' + (Word @(0x10D11, 0x10D1E, 0x10D03, 0x10D1D, 0x10D01))) }
foreach ($class in 'RichEdit20W', 'RICHEDIT50W') {
  foreach ($way in @(@('as it is', 0, $false, 0), @('Unicode order, paragraph right to left', 0x80, $true, 1), @('Unicode order, paragraph right to left and back', 0x80, $true, 5), @('Unicode order, text there first, paragraph right to left and back', 0x80, $true, 8), @('paragraph right to left and back, no Unicode order', 0, $true, 5))) {
    foreach ($t in $texts.Keys) {
      $face = if ($t -eq 'Rohingya' -or $t -like '*then*') { 'RLI Sans' } else { 'Segoe UI' }
      $pic = if ($t -like '*Rohingya') { "rich-$class-$($way[0])-$t" } else { $null }
      Write-Host "RICH $class | $($way[0]) | $t | $([Rich]::One($class, $face, $texts[$t], $way[1], $way[2], $pic, $way[3]))"
    }
  }
}
