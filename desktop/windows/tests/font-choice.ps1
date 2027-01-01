# Which font Windows draws Rohingya letters with, in each of its text systems.
#
#   -Step measure   reads only; every result is one line that starts with "FONT-CHOICE |"
#   -Step apply     one registry trial (-Trial systemlink | surrogate | surrogate-typeface | control), for throwaway machines only
#
# Start each step in its own process: the text systems keep what they read at the first use.
param(
  [ValidateSet('measure', 'apply')][string]$Step = 'measure',
  [string]$Phase = 'A',
  [ValidateSet('control', 'systemlink', 'surrogate', 'surrogate-typeface')][string]$Trial = 'control',
  [string]$Os = $env:MATRIX_OS
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = New-Object Text.UTF8Encoding $false

$FontKey = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
$LinkKey = "$FontKey\FontLink\SystemLink"
$SurrogateKey = "$FontKey\LanguagePack\SurrogateFallback"
$Prefix = "FONT-CHOICE | os=$Os | phase=$Phase | trial=$Trial"

function Write-Result([string]$System, [string]$Text) { [Console]::WriteLine("$Prefix | system=$System | $Text") }

if ($Step -eq 'apply') {
  if ($env:GITHUB_ACTIONS -ne 'true') { throw 'The trials change machine settings and run on throwaway machines only.' }
  switch ($Trial) {
    'systemlink' {
      $before = @((Get-ItemProperty $LinkKey).'Segoe UI')
      Set-ItemProperty $LinkKey -Name 'Segoe UI' -Type MultiString -Value ([string[]]($before + 'RLISans-Regular.ttf,RLI Sans'))
      Write-Result 'trial' "applied=SystemLink 'Segoe UI' | now=$(@((Get-ItemProperty $LinkKey).'Segoe UI') -join ' ; ')"
    }
    'surrogate' {
      if (-not (Test-Path $SurrogateKey)) { New-Item $SurrogateKey -Force | Out-Null }
      $before = (Get-Item $SurrogateKey).GetValue('Plane1')
      Set-ItemProperty $SurrogateKey -Name 'Plane1' -Type String -Value 'RLI Sans'
      Write-Result 'trial' "applied=SurrogateFallback Plane1 | before=$before | now=$((Get-Item $SurrogateKey).GetValue('Plane1'))"
    }
    'surrogate-typeface' {
      $key = "$SurrogateKey\Segoe UI"
      if (-not (Test-Path $key)) { New-Item $key -Force | Out-Null }
      Set-ItemProperty $key -Name 'Plane1' -Type String -Value 'RLI Sans'
      Write-Result 'trial' "applied=SurrogateFallback\Segoe UI Plane1 | now=$((Get-Item $key).GetValue('Plane1'))"
    }
    'control' { Write-Result 'trial' 'applied=nothing' }
  }
  return
}

Add-Type -AssemblyName System.Drawing
Add-Type -TypeDefinition @'
using System;
using System.Collections.Generic;
using System.Runtime.InteropServices;
using System.Text;

namespace FontChoice
{
    static class Report
    {
        public static string Prefix = "";
        public static void Line(string system, string text)
        {
            Console.WriteLine(Prefix + " | system=" + system + " | " + text);
            Console.Out.Flush();
        }
        public static string Hex(ushort[] values, int count)
        {
            var s = new StringBuilder();
            for (int i = 0; i < count; i++) s.Append(i == 0 ? "" : ",").Append(values[i].ToString("X4"));
            return s.ToString();
        }
        public static string Tag(uint tag)
        {
            if (tag == 0) return "(0)";
            return Encoding.ASCII.GetString(BitConverter.GetBytes(tag)).Replace('\0', '.');
        }
    }

    // ---------------------------------------------------------------- DirectWrite

    [ComImport, Guid("688e1a58-5094-47c8-adc8-fbcea60ae92b"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    public interface IDWriteTextAnalysisSource
    {
        [PreserveSig] int GetTextAtPosition(uint position, out IntPtr text, out uint length);
        [PreserveSig] int GetTextBeforePosition(uint position, out IntPtr text, out uint length);
        [PreserveSig] int GetParagraphReadingDirection();
        [PreserveSig] int GetLocaleName(uint position, out uint length, out IntPtr locale);
        [PreserveSig] int GetNumberSubstitution(uint position, out uint length, out IntPtr substitution);
    }

    [ComImport, Guid("5810cd44-0ca0-4701-b3fa-bec5182ae4f6"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    public interface IDWriteTextAnalysisSink
    {
        [PreserveSig] int SetScriptAnalysis(uint position, uint length, ref ScriptAnalysis analysis);
        [PreserveSig] int SetLineBreakpoints(uint position, uint length, IntPtr breakpoints);
        [PreserveSig] int SetBidiLevel(uint position, uint length, byte explicitLevel, byte resolvedLevel);
        [PreserveSig] int SetNumberSubstitution(uint position, uint length, IntPtr substitution);
    }

    [ComImport, Guid("ef8a8135-5cc6-45fe-8825-c5a0724eb819"), InterfaceType(ComInterfaceType.InterfaceIsIUnknown)]
    public interface IDWriteTextRenderer
    {
        [PreserveSig] int IsPixelSnappingDisabled(IntPtr context, out int disabled);
        [PreserveSig] int GetCurrentTransform(IntPtr context, IntPtr matrix);
        [PreserveSig] int GetPixelsPerDip(IntPtr context, out float pixels);
        [PreserveSig] int DrawGlyphRun(IntPtr context, float x, float y, int measuringMode, ref GlyphRun run, IntPtr description, IntPtr effect);
        [PreserveSig] int DrawUnderline(IntPtr context, float x, float y, IntPtr underline, IntPtr effect);
        [PreserveSig] int DrawStrikethrough(IntPtr context, float x, float y, IntPtr strikethrough, IntPtr effect);
        [PreserveSig] int DrawInlineObject(IntPtr context, float x, float y, IntPtr inlineObject, int sideways, int rightToLeft, IntPtr effect);
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct ScriptAnalysis { public ushort Script; public uint Shapes; }

    [StructLayout(LayoutKind.Sequential)]
    public struct ScriptInfo { public uint IsoCode, IsoNumber, ClusterLookahead, JustificationCharacter, Flags; }

    [StructLayout(LayoutKind.Sequential)]
    public struct GlyphRun
    {
        public IntPtr Face; public float EmSize; public uint Count;
        public IntPtr Indices, Advances, Offsets;
        public int Sideways; public uint BidiLevel;
    }

    [ComVisible(true), ClassInterface(ClassInterfaceType.None)]
    public class TextSource : IDWriteTextAnalysisSource, IDWriteTextAnalysisSink
    {
        readonly IntPtr text, locale; readonly uint length;
        public readonly List<string> Scripts = new List<string>(), Levels = new List<string>();
        public readonly List<ScriptAnalysis> Analyses = new List<ScriptAnalysis>();
        public byte Level;

        public TextSource(string value, string localeName)
        {
            text = Marshal.StringToHGlobalUni(value); length = (uint)value.Length;
            locale = Marshal.StringToHGlobalUni(localeName);
        }
        public int GetTextAtPosition(uint position, out IntPtr t, out uint n)
        {
            t = position < length ? new IntPtr(text.ToInt64() + 2 * position) : IntPtr.Zero;
            n = position < length ? length - position : 0; return 0;
        }
        public int GetTextBeforePosition(uint position, out IntPtr t, out uint n)
        {
            t = position > 0 && position <= length ? text : IntPtr.Zero; n = t == IntPtr.Zero ? 0 : position; return 0;
        }
        public int GetParagraphReadingDirection() { return 0; }
        public int GetLocaleName(uint position, out uint n, out IntPtr l) { l = locale; n = length - position; return 0; }
        public int GetNumberSubstitution(uint position, out uint n, out IntPtr s) { s = IntPtr.Zero; n = length - position; return 0; }

        public int SetScriptAnalysis(uint position, uint n, ref ScriptAnalysis a) { Analyses.Add(a); Scripts.Add(position + "+" + n); return 0; }
        public int SetLineBreakpoints(uint position, uint n, IntPtr b) { return 0; }
        public int SetBidiLevel(uint position, uint n, byte e, byte r) { Level = r; Levels.Add(position + "+" + n + ":level" + r); return 0; }
        public int SetNumberSubstitution(uint position, uint n, IntPtr s) { return 0; }
    }

    [ComVisible(true), ClassInterface(ClassInterfaceType.None)]
    public class RunReader : IDWriteTextRenderer
    {
        public readonly List<string> Runs = new List<string>();
        readonly DirectWrite owner;
        public RunReader(DirectWrite d) { owner = d; }
        public int IsPixelSnappingDisabled(IntPtr c, out int disabled) { disabled = 0; return 0; }
        public int GetCurrentTransform(IntPtr c, IntPtr m) { Marshal.Copy(new float[] { 1, 0, 0, 1, 0, 0 }, 0, m, 6); return 0; }
        public int GetPixelsPerDip(IntPtr c, out float p) { p = 1; return 0; }
        public int DrawGlyphRun(IntPtr c, float x, float y, int mode, ref GlyphRun run, IntPtr d, IntPtr e)
        {
            var g = new short[run.Count]; Marshal.Copy(run.Indices, g, 0, g.Length);
            var u = new ushort[g.Length]; Buffer.BlockCopy(g, 0, u, 0, 2 * g.Length);
            Runs.Add(owner.FamilyOfFace(run.Face) + " glyphs=" + Report.Hex(u, u.Length) + " level=" + run.BidiLevel);
            return 0;
        }
        public int DrawUnderline(IntPtr c, float x, float y, IntPtr u, IntPtr e) { return 0; }
        public int DrawStrikethrough(IntPtr c, float x, float y, IntPtr s, IntPtr e) { return 0; }
        public int DrawInlineObject(IntPtr c, float x, float y, IntPtr o, int s, int r, IntPtr e) { return 0; }
    }

    // The interfaces that Windows implements are called by their place in the method table (dwrite.h, dwrite_1.h, dwrite_2.h).
    public class DirectWrite
    {
        [DllImport("dwrite.dll")] static extern int DWriteCreateFactory(int type, ref Guid iid, out IntPtr factory);

        delegate int GetObject(IntPtr self, out IntPtr result);
        delegate int GetObjectFlag(IntPtr self, out IntPtr result, int flag);
        delegate int GetObjectAt(IntPtr self, uint index, out IntPtr result);
        delegate uint GetNumber(IntPtr self);
        delegate int FindFamily(IntPtr self, [MarshalAs(UnmanagedType.LPWStr)] string name, out uint index, out int exists);
        delegate int FontFromFace(IntPtr self, IntPtr face, out IntPtr font);
        delegate int HasCharacter(IntPtr self, uint character, out int exists);
        delegate int StringLength(IntPtr self, uint index, out uint length);
        delegate int StringAt(IntPtr self, uint index, [Out, MarshalAs(UnmanagedType.LPWStr)] StringBuilder text, uint size);
        delegate int Files(IntPtr self, ref uint count, [Out] IntPtr[] files);
        delegate int ReferenceKey(IntPtr self, out IntPtr key, out uint size);
        delegate int PathLength(IntPtr self, IntPtr key, uint size, out uint length);
        delegate int PathText(IntPtr self, IntPtr key, uint size, [Out, MarshalAs(UnmanagedType.LPWStr)] StringBuilder path, uint length);
        delegate int GlyphIndices(IntPtr self, uint[] characters, uint count, [Out] ushort[] glyphs);
        delegate int MapCharacters(IntPtr self, IDWriteTextAnalysisSource source, uint position, uint length, IntPtr collection,
            [MarshalAs(UnmanagedType.LPWStr)] string family, int weight, int style, int stretch, out uint mapped, out IntPtr font, out float scale);
        delegate int CreateFormat(IntPtr self, [MarshalAs(UnmanagedType.LPWStr)] string family, IntPtr collection, int weight, int style, int stretch,
            float size, [MarshalAs(UnmanagedType.LPWStr)] string locale, out IntPtr format);
        delegate int CreateLayout(IntPtr self, [MarshalAs(UnmanagedType.LPWStr)] string text, uint length, IntPtr format, float width, float height, out IntPtr layout);
        delegate int DrawLayout(IntPtr self, IntPtr context, IDWriteTextRenderer renderer, float x, float y);
        delegate int Analyze(IntPtr self, IDWriteTextAnalysisSource source, uint position, uint length, IDWriteTextAnalysisSink sink);
        delegate int ScriptProperties(IntPtr self, ScriptAnalysis analysis, out ScriptInfo info);
        delegate int GetGlyphs(IntPtr self, [MarshalAs(UnmanagedType.LPWStr)] string text, uint length, IntPtr face, int sideways, int rightToLeft,
            ref ScriptAnalysis analysis, [MarshalAs(UnmanagedType.LPWStr)] string locale, IntPtr substitution, IntPtr features, IntPtr featureLengths,
            uint featureRanges, uint maxGlyphs, [Out] ushort[] clusters, [Out] ushort[] textProperties, [Out] ushort[] glyphs, [Out] ushort[] glyphProperties, out uint count);

        readonly IntPtr factory, collection;

        static T At<T>(IntPtr self, int slot) where T : class
        {
            IntPtr method = Marshal.ReadIntPtr(Marshal.ReadIntPtr(self), slot * IntPtr.Size);
            return Marshal.GetDelegateForFunctionPointer(method, typeof(T)) as T;
        }
        static void Check(int hr, string call)
        {
            if (hr < 0) throw new Exception(call + " returned 0x" + hr.ToString("X8"));
        }
        static IntPtr Query(IntPtr self, string iid)
        {
            Guid g = new Guid(iid); IntPtr result; Check(Marshal.QueryInterface(self, ref g, out result), "QueryInterface " + iid); return result;
        }

        public DirectWrite()
        {
            Guid iid = new Guid("0439fc60-ca44-4994-8dee-3a9af7b732ec"); // IDWriteFactory2
            Check(DWriteCreateFactory(0, ref iid, out factory), "DWriteCreateFactory");
            Check(At<GetObjectFlag>(factory, 3)(factory, out collection, 1), "GetSystemFontCollection");
        }

        static string FamilyName(IntPtr family)
        {
            IntPtr names; Check(At<GetObject>(family, 6)(family, out names), "GetFamilyNames");
            uint n; Check(At<StringLength>(names, 7)(names, 0, out n), "GetStringLength");
            var s = new StringBuilder((int)n + 1); Check(At<StringAt>(names, 8)(names, 0, s, n + 1), "GetString");
            return s.ToString();
        }
        static string FamilyOfFont(IntPtr font)
        {
            IntPtr family; Check(At<GetObject>(font, 3)(font, out family), "GetFontFamily"); return FamilyName(family);
        }
        public string FamilyOfFace(IntPtr face)
        {
            IntPtr font; Check(At<FontFromFace>(collection, 6)(collection, face, out font), "GetFontFromFontFace"); return FamilyOfFont(font);
        }
        static IntPtr FaceOf(IntPtr font)
        {
            IntPtr face; Check(At<GetObject>(font, 13)(font, out face), "CreateFontFace"); return face;
        }
        static string PathOf(IntPtr face)
        {
            uint count = 1; var files = new IntPtr[1];
            Check(At<Files>(face, 4)(face, ref count, files), "GetFiles");
            IntPtr key, loader; uint size, n;
            Check(At<ReferenceKey>(files[0], 3)(files[0], out key, out size), "GetReferenceKey");
            Check(At<GetObject>(files[0], 4)(files[0], out loader), "GetLoader");
            IntPtr local = Query(loader, "b2d9f3ec-c9fe-4a11-a2ec-d86208f7c0a2"); // IDWriteLocalFontFileLoader
            Check(At<PathLength>(local, 4)(local, key, size, out n), "GetFilePathLengthFromKey");
            var s = new StringBuilder((int)n + 1);
            Check(At<PathText>(local, 5)(local, key, size, s, n + 1), "GetFilePathFromKey");
            return s.ToString();
        }
        IntPtr FontOf(string name)
        {
            uint index; int exists; Check(At<FindFamily>(collection, 5)(collection, name, out index, out exists), "FindFamilyName");
            if (exists == 0) return IntPtr.Zero;
            IntPtr family, font;
            Check(At<GetObjectAt>(collection, 4)(collection, index, out family), "GetFontFamily");
            Check(At<GetObjectAt>(family, 5)(family, 0, out font), "GetFont");
            return font;
        }
        static ushort[] Nominal(IntPtr face, uint[] characters)
        {
            var g = new ushort[characters.Length];
            Check(At<GlyphIndices>(face, 11)(face, characters, (uint)characters.Length, g), "GetGlyphIndices"); return g;
        }

        public string[] Covering(uint character)
        {
            var found = new List<string>();
            uint families = At<GetNumber>(collection, 3)(collection);
            for (uint i = 0; i < families; i++)
            {
                IntPtr family; Check(At<GetObjectAt>(collection, 4)(collection, i, out family), "GetFontFamily");
                uint fonts = At<GetNumber>(family, 4)(family);
                for (uint j = 0; j < fonts; j++)
                {
                    IntPtr font; int has; Check(At<GetObjectAt>(family, 5)(family, j, out font), "GetFont");
                    Check(At<HasCharacter>(font, 12)(font, character, out has), "HasCharacter");
                    if (has == 0) continue;
                    string name = FamilyName(family);
                    if (!found.Contains(name)) found.Add(name);
                    Report.Line("installed-fonts", "covers=U+" + character.ToString("X") + " | family=" + name + " | file=" + PathOf(FaceOf(font)));
                }
            }
            Report.Line("installed-fonts", "families=" + families + " | covering U+" + character.ToString("X") + "=" + found.Count + " | names=" + string.Join("; ", found.ToArray()));
            return found.ToArray();
        }

        public void Fallback(string text, string family, string locale)
        {
            IntPtr fallback; Check(At<GetObject>(factory, 26)(factory, out fallback), "GetSystemFontFallback");
            var source = new TextSource(text, locale);
            for (uint at = 0; at < text.Length; )
            {
                uint mapped; IntPtr font; float scale;
                Check(At<MapCharacters>(fallback, 3)(fallback, source, at, (uint)text.Length - at, IntPtr.Zero, family, 400, 0, 5, out mapped, out font, out scale), "MapCharacters");
                string picked = font == IntPtr.Zero ? "(none)" : FamilyOfFont(font);
                Report.Line("DirectWrite-MapCharacters", "base=" + family + " | locale=" + locale + " | picked=" + picked + " | detail=position " + at + " mappedLength " + mapped + " of " + text.Length + " scale " + scale);
                if (mapped == 0) break;
                at += mapped;
            }
        }

        public void Layout(string text, string family, string locale)
        {
            IntPtr format, layout;
            Check(At<CreateFormat>(factory, 15)(factory, family, IntPtr.Zero, 400, 0, 5, 20f, locale, out format), "CreateTextFormat");
            Check(At<CreateLayout>(factory, 18)(factory, text, (uint)text.Length, format, 1000f, 200f, out layout), "CreateTextLayout");
            var reader = new RunReader(this);
            Check(At<DrawLayout>(layout, 58)(layout, IntPtr.Zero, reader, 0, 0), "Draw");
            Report.Line("DirectWrite-TextLayout", "base=" + family + " | locale=" + locale + " | picked=" + string.Join(" ; ", reader.Runs.ToArray()));
        }

        // The script that DirectWrite itself names for a text.
        public void Script(string text, string expected)
        {
            IntPtr analyzer; Check(At<GetObject>(factory, 21)(factory, out analyzer), "CreateTextAnalyzer");
            var source = new TextSource(text, "en-us");
            Check(At<Analyze>(analyzer, 3)(analyzer, source, 0, (uint)text.Length, source), "AnalyzeScript");
            IntPtr analyzer1 = Query(analyzer, "80DAD800-E21F-4E83-96CE-BFCCE500DB7C");
            ScriptInfo info; Check(At<ScriptProperties>(analyzer1, 14)(analyzer1, source.Analyses[0], out info), "GetScriptProperties");
            Report.Line("check-script-names", "expected=" + expected + " | DirectWrite=" + Report.Tag(info.IsoCode) + "(" + info.IsoNumber + ") | index=" + source.Analyses[0].Script + " | shapes=" + source.Analyses[0].Shapes);
        }

        public void Shape(string text, uint[] characters, string family, string locale)
        {
            IntPtr font = FontOf(family);
            if (font == IntPtr.Zero) { Report.Line("DirectWrite-shaping", "font=" + family + " | not installed"); return; }
            IntPtr face = FaceOf(font), analyzer;
            Check(At<GetObject>(factory, 21)(factory, out analyzer), "CreateTextAnalyzer");
            var source = new TextSource(text, locale);
            Check(At<Analyze>(analyzer, 3)(analyzer, source, 0, (uint)text.Length, source), "AnalyzeScript");
            Check(At<Analyze>(analyzer, 4)(analyzer, source, 0, (uint)text.Length, source), "AnalyzeBidi");
            IntPtr analyzer1 = Query(analyzer, "80DAD800-E21F-4E83-96CE-BFCCE500DB7C"); // IDWriteTextAnalyzer1
            var scripts = new List<string>();
            for (int i = 0; i < source.Analyses.Count; i++)
            {
                ScriptInfo info; Check(At<ScriptProperties>(analyzer1, 14)(analyzer1, source.Analyses[i], out info), "GetScriptProperties");
                scripts.Add(source.Scripts[i] + ":" + Report.Tag(info.IsoCode) + "(" + info.IsoNumber + ")");
            }
            ScriptAnalysis a = source.Analyses[0]; uint n = 0; int max = 64;
            var glyphs = new ushort[max];
            int hr = At<GetGlyphs>(analyzer, 7)(analyzer, text, (uint)text.Length, face, 0, source.Level & 1, ref a, locale, IntPtr.Zero, IntPtr.Zero, IntPtr.Zero, 0,
                (uint)max, new ushort[max], new ushort[max], glyphs, new ushort[max], out n);
            Report.Line("DirectWrite-shaping", "font=" + family + " | script=" + string.Join(",", scripts.ToArray()) + " | bidi=" + string.Join(",", source.Levels.ToArray())
                + " | hr=0x" + hr.ToString("X8") + " | glyphCount=" + n + " | shaped=" + Report.Hex(glyphs, (int)n) + " | unshaped=" + Report.Hex(Nominal(face, characters), characters.Length));
        }
    }

    // ---------------------------------------------------------------- GDI and Uniscribe

    public static class Gdi
    {
        [StructLayout(LayoutKind.Sequential)] public struct Rect { public int Left, Top, Right, Bottom; }
        [StructLayout(LayoutKind.Sequential)] struct BitmapInfo
        {
            public int Size, Width, Height; public short Planes, BitCount; public int Compression, SizeImage, XPels, YPels, Used, Important, Color;
        }
        [StructLayout(LayoutKind.Sequential)] struct ScriptItem { public int Position; public ushort Analysis, State; }

        [DllImport("gdi32.dll")] static extern IntPtr CreateCompatibleDC(IntPtr dc);
        [DllImport("gdi32.dll")] static extern bool DeleteDC(IntPtr dc);
        [DllImport("gdi32.dll")] static extern IntPtr SelectObject(IntPtr dc, IntPtr o);
        [DllImport("gdi32.dll")] static extern bool DeleteObject(IntPtr o);
        [DllImport("gdi32.dll")] static extern bool GdiFlush();
        [DllImport("gdi32.dll")] static extern IntPtr CreateDIBSection(IntPtr dc, ref BitmapInfo info, uint usage, out IntPtr bits, IntPtr section, uint offset);
        [DllImport("gdi32.dll", CharSet = CharSet.Unicode)] static extern IntPtr CreateFontW(int height, int width, int escapement, int orientation, int weight, uint italic, uint underline,
            uint strikeout, uint charset, uint outPrecision, uint clipPrecision, uint quality, uint pitch, string face);
        [DllImport("gdi32.dll", CharSet = CharSet.Unicode)] static extern int GetTextFaceW(IntPtr dc, int count, StringBuilder face);
        [DllImport("gdi32.dll", CharSet = CharSet.Unicode)] static extern uint GetGlyphIndicesW(IntPtr dc, string text, int count, [Out] ushort[] glyphs, uint flags);
        [DllImport("gdi32.dll", CharSet = CharSet.Unicode)] static extern bool ExtTextOutW(IntPtr dc, int x, int y, uint options, IntPtr rect, string text, uint count, IntPtr dx);
        [DllImport("gdi32.dll")] static extern uint SetTextColor(IntPtr dc, uint color);
        [DllImport("gdi32.dll")] static extern int SetBkMode(IntPtr dc, int mode);
        [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int DrawTextW(IntPtr dc, string text, int count, ref Rect rect, uint format);
        [DllImport("gdi32.dll", CharSet = CharSet.Unicode)] internal static extern IntPtr CreateEnhMetaFileW(IntPtr dc, string file, IntPtr rect, string description);
        [DllImport("gdi32.dll")] internal static extern IntPtr CloseEnhMetaFile(IntPtr dc);
        [DllImport("gdi32.dll")] static extern uint GetEnhMetaFileBits(IntPtr metafile, uint size, [Out] byte[] bits);
        [DllImport("gdi32.dll")] static extern bool DeleteEnhMetaFile(IntPtr metafile);

        [DllImport("usp10.dll", CharSet = CharSet.Unicode)] static extern int ScriptStringAnalyse(IntPtr dc, string text, int count, int glyphs, int charset, uint flags, int width,
            IntPtr control, IntPtr state, IntPtr dx, IntPtr tabs, IntPtr inClass, out IntPtr analysis);
        [DllImport("usp10.dll")] static extern int ScriptStringOut(IntPtr analysis, int x, int y, uint options, IntPtr rect, int min, int max, bool disabled);
        [DllImport("usp10.dll")] static extern int ScriptStringFree(ref IntPtr analysis);
        [DllImport("usp10.dll", CharSet = CharSet.Unicode)] static extern int ScriptGetCMap(IntPtr dc, ref IntPtr cache, string text, int count, uint flags, [Out] ushort[] glyphs);
        [DllImport("usp10.dll")] static extern int ScriptFreeCache(ref IntPtr cache);
        [DllImport("usp10.dll", CharSet = CharSet.Unicode)] static extern int ScriptItemizeOpenType(string text, int count, int maxItems, IntPtr control, IntPtr state,
            [Out] ScriptItem[] items, [Out] uint[] tags, out int found);
        [DllImport("usp10.dll", CharSet = CharSet.Unicode)] static extern int ScriptShapeOpenType(IntPtr dc, ref IntPtr cache, ref uint analysis, uint script, uint language, IntPtr rangeChars,
            IntPtr rangeProperties, int ranges, string text, int count, int maxGlyphs, [Out] ushort[] clusters, [Out] ushort[] charProperties, [Out] ushort[] glyphs, [Out] uint[] glyphProperties, out int found);

        const uint AnalyseFlags = 0x20 | 0x80 | 0x1000; // SSA_FALLBACK, SSA_GLYPHS, SSA_LINK
        const uint ForMetafile = 0x800;                 // SSA_METAFILE
        const int Width = 200, Height = 64;

        static IntPtr MakeFont(string face) { return CreateFontW(-24, 0, 0, 0, 400, 0, 0, 0, 1, 0, 0, 3, 0, face); }

        static int Draw(IntPtr dc, string api, string text, int x, int y)
        {
            if (api == "ExtTextOut") return ExtTextOutW(dc, x, y, 0, IntPtr.Zero, text, (uint)text.Length, IntPtr.Zero) ? 0 : -1;
            if (api == "DrawText")
            {
                var r = new Rect { Left = x, Top = y, Right = Width, Bottom = Height };
                return DrawTextW(dc, text, text.Length, ref r, 0x800 | 0x20) > 0 ? 0 : -1; // DT_NOPREFIX, DT_SINGLELINE
            }
            IntPtr analysis;
            int hr = ScriptStringAnalyse(dc, text, text.Length, text.Length * 2 + 16, -1, AnalyseFlags | (api == "ScriptString-EMF" ? ForMetafile : 0), 0, IntPtr.Zero, IntPtr.Zero, IntPtr.Zero, IntPtr.Zero, IntPtr.Zero, out analysis);
            if (hr < 0) return hr;
            hr = ScriptStringOut(analysis, x, y, 0, IntPtr.Zero, 0, 0, false);
            ScriptStringFree(ref analysis);
            return hr;
        }

        // The ink of the drawn text, cut to its own box, one string for each row.
        static string[] Ink(string face, Action<IntPtr> draw)
        {
            IntPtr dc = CreateCompatibleDC(IntPtr.Zero), bits, font = MakeFont(face);
            var info = new BitmapInfo { Size = 40, Width = Width, Height = -Height, Planes = 1, BitCount = 32 };
            IntPtr bitmap = CreateDIBSection(dc, ref info, 0, out bits, IntPtr.Zero, 0);
            IntPtr oldBitmap = SelectObject(dc, bitmap), oldFont = SelectObject(dc, font);
            SetTextColor(dc, 0xFFFFFF); SetBkMode(dc, 1);
            draw(dc);
            GdiFlush();
            var p = new int[Width * Height]; Marshal.Copy(bits, p, 0, p.Length);
            SelectObject(dc, oldBitmap); SelectObject(dc, oldFont); DeleteObject(bitmap); DeleteObject(font); DeleteDC(dc);
            int left = Width, right = -1, top = Height, bottom = -1;
            for (int i = 0; i < p.Length; i++)
                if ((p[i] & 0xFFFFFF) != 0)
                {
                    left = Math.Min(left, i % Width); right = Math.Max(right, i % Width); top = Math.Min(top, i / Width); bottom = Math.Max(bottom, i / Width);
                }
            var rows = new List<string>();
            for (int y = top; y <= bottom; y++)
            {
                var row = new StringBuilder();
                for (int x = left; x <= right; x++) row.Append((p[y * Width + x] & 0xFFFFFF) != 0 ? '#' : '.');
                rows.Add(row.ToString());
            }
            return rows.ToArray();
        }

        static string Size(string[] ink) { return ink.Length == 0 ? "no ink" : ink[0].Length + "x" + ink.Length; }

        // The test letters all differ, so two or more shapes that are all equal are missing-letter boxes. Returns 0 when they differ.
        static int EqualShapes(string[] ink)
        {
            var shapes = new List<string>(); var shape = new StringBuilder();
            int width = ink.Length == 0 ? 0 : ink[0].Length;
            for (int x = 0; x <= width; x++)
            {
                var column = new StringBuilder();
                if (x < width) foreach (string row in ink) column.Append(row[x]);
                if (column.ToString().IndexOf('#') >= 0) shape.Append(column).Append('|');
                else if (shape.Length > 0) { shapes.Add(shape.ToString()); shape.Length = 0; }
            }
            foreach (string s in shapes) if (s != shapes[0]) return 0;
            return shapes.Count;
        }

        // What was drawn with the base font is compared with the same text drawn with each font that has the letters.
        public static void Pixels(string text, string face, string[] candidates)
        {
            foreach (string api in new[] { "ExtTextOut", "DrawText", "ScriptString" })
            {
                int hr = 0;
                string[] ink = Ink(face, dc => hr = Draw(dc, api, text, 10, 10));
                string drawn = string.Join("\n", ink);
                var same = new List<string>();
                foreach (string c in candidates)
                {
                    string font = c;
                    if (string.Join("\n", Ink(font, dc => Draw(dc, api, text, 10, 10))) == drawn) same.Add(font);
                }
                int boxes = EqualShapes(ink);
                if (boxes > 1) same.Add(boxes + " equal boxes, the sign for a missing letter");
                Report.Line("GDI-pixels-" + api, "base=" + face + " | picked=" + (ink.Length == 0 ? "(no ink)" : same.Count == 0 ? "(no exact match)" : string.Join("; ", same.ToArray())) + " | detail=ink " + Size(ink) + " result 0x" + hr.ToString("X8"));
                if (api == "ExtTextOut" && face == "Segoe UI") foreach (string row in ink) Report.Line("GDI-picture-" + api, "base=" + face + " | " + row);
            }
        }

        public static void Picture(string text, string face)
        {
            foreach (string row in Ink(face, dc => Draw(dc, "ExtTextOut", text, 10, 10))) Report.Line("GDI-picture-explicit", "font=" + face + " | " + row);
        }

        public static void Coverage(string text, string face)
        {
            IntPtr dc = CreateCompatibleDC(IntPtr.Zero), font = MakeFont(face), old = SelectObject(dc, font), cache = IntPtr.Zero;
            var selected = new StringBuilder(64); GetTextFaceW(dc, 64, selected);
            var byGdi = new ushort[text.Length]; var byUniscribe = new ushort[text.Length];
            GetGlyphIndicesW(dc, text, text.Length, byGdi, 1);
            int hr = ScriptGetCMap(dc, ref cache, text, text.Length, 0, byUniscribe);
            ScriptFreeCache(ref cache);
            Report.Line("GDI-coverage", "base=" + face + " | selected=" + selected + " | GetGlyphIndices=" + Report.Hex(byGdi, byGdi.Length) + " | ScriptGetCMap=" + Report.Hex(byUniscribe, byUniscribe.Length) + " hr=0x" + hr.ToString("X8"));
            SelectObject(dc, old); DeleteObject(font); DeleteDC(dc);
        }

        public static void Metafile(string text, string face)
        {
            foreach (string api in new[] { "ScriptString-EMF", "ExtTextOut", "DrawText" })
            {
                IntPtr dc = CreateEnhMetaFileW(IntPtr.Zero, null, IntPtr.Zero, null), font = MakeFont(face), old = SelectObject(dc, font);
                int hr = Draw(dc, api, text, 10, 10);
                SelectObject(dc, old);
                string records = Records(CloseEnhMetaFile(dc));
                DeleteObject(font);
                Report.Line("GDI-metafile-" + api.Replace("-EMF", ""), "base=" + face + " | picked=" + records + " | detail=result 0x" + hr.ToString("X8"));
            }
        }

        // The fonts that were selected when text was written, with the characters or glyph numbers that were written.
        public static string Records(IntPtr metafile)
        {
            uint size = GetEnhMetaFileBits(metafile, 0, null); var b = new byte[size]; GetEnhMetaFileBits(metafile, size, b);
            DeleteEnhMetaFile(metafile);
            var fonts = new Dictionary<uint, string>(); string current = "(default)"; var output = new List<string>();
            for (int at = 0; at + 8 <= b.Length; )
            {
                uint type = BitConverter.ToUInt32(b, at); int length = BitConverter.ToInt32(b, at + 4);
                if (length < 8) break;
                if (type == 82) // EMR_EXTCREATEFONTINDIRECTW
                {
                    string name = Encoding.Unicode.GetString(b, at + 40, 64); int end = name.IndexOf('\0');
                    fonts[BitConverter.ToUInt32(b, at + 8)] = end < 0 ? name : name.Substring(0, end);
                }
                else if (type == 37 && fonts.ContainsKey(BitConverter.ToUInt32(b, at + 8))) current = fonts[BitConverter.ToUInt32(b, at + 8)]; // EMR_SELECTOBJECT
                else if (type == 84) // EMR_EXTTEXTOUTW
                    output.Add(current + " " + Units(b, at + BitConverter.ToInt32(b, at + 48), BitConverter.ToInt32(b, at + 44), BitConverter.ToUInt32(b, at + 52)));
                else if (type == 108) // EMR_SMALLTEXTOUT
                {
                    uint options = BitConverter.ToUInt32(b, at + 20);
                    output.Add(current + " " + Units(b, at + ((options & 0x100) != 0 ? 36 : 52), BitConverter.ToInt32(b, at + 16), options));
                }
                at += length;
            }
            return (output.Count == 0 ? "(no text record)" : string.Join(" ; ", output.ToArray())) + " | fonts created=" + string.Join(",", new List<string>(fonts.Values).ToArray());
        }
        static string Units(byte[] b, int at, int count, uint options)
        {
            var s = new StringBuilder((options & 0x10) != 0 ? "glyphs=" : "characters=");
            bool small = (options & 0x200) != 0;
            for (int i = 0; i < count; i++) s.Append(i == 0 ? "" : ",").Append(small ? b[at + i].ToString("X2") : BitConverter.ToUInt16(b, at + 2 * i).ToString("X4"));
            return s.ToString();
        }

        public static void Shape(string text, string face)
        {
            var items = new ScriptItem[16]; var tags = new uint[16]; int found;
            int hr = ScriptItemizeOpenType(text, text.Length, 15, IntPtr.Zero, IntPtr.Zero, items, tags, out found);
            if (hr < 0) { Report.Line("Uniscribe-shaping", "font=" + face + " | ScriptItemizeOpenType=0x" + hr.ToString("X8")); return; }
            IntPtr dc = CreateCompatibleDC(IntPtr.Zero), font = MakeFont(face), old = SelectObject(dc, font), cache = IntPtr.Zero;
            for (int i = 0; i < found; i++)
            {
                int from = items[i].Position, n = items[i + 1].Position - from, count;
                string part = text.Substring(from, n);
                uint analysis = items[i].Analysis | (uint)items[i].State << 16; var glyphs = new ushort[64];
                hr = ScriptShapeOpenType(dc, ref cache, ref analysis, tags[i], 0, IntPtr.Zero, IntPtr.Zero, 0, part, n, 64, new ushort[64], new ushort[64], glyphs, new uint[64], out count);
                Report.Line("Uniscribe-shaping", "font=" + face + " | item=" + from + "+" + n + " | tag=" + Report.Tag(tags[i]) + " | script=" + (items[i].Analysis & 0x3FF) + " | rtl=" + (items[i].Analysis >> 10 & 1)
                    + " | level=" + (items[i].State & 0x1F) + " | ScriptShapeOpenType=0x" + hr.ToString("X8") + (hr == unchecked((int)0x80040200) ? " (script not in font)" : "") + (hr < 0 ? "" : " | glyphCount=" + count + " | shaped=" + Report.Hex(glyphs, count)));
            }
            ScriptFreeCache(ref cache); SelectObject(dc, old); DeleteObject(font); DeleteDC(dc);
        }
    }

    // ---------------------------------------------------------------- RichEdit

    public static class RichEdit
    {
        [StructLayout(LayoutKind.Sequential)] struct FormatRange { public IntPtr Dc, Target; public Gdi.Rect Area, Page; public int Min, Max; }

        [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)] static extern IntPtr LoadLibraryW(string file);
        [DllImport("user32.dll", CharSet = CharSet.Unicode, SetLastError = true)] static extern IntPtr CreateWindowExW(uint ex, string cls, string name, uint style, int x, int y, int w, int h, IntPtr parent, IntPtr menu, IntPtr instance, IntPtr param);
        [DllImport("user32.dll")] static extern bool DestroyWindow(IntPtr window);
        [DllImport("user32.dll")] static extern IntPtr SendMessageW(IntPtr window, uint message, IntPtr w, IntPtr l);
        [DllImport("user32.dll", EntryPoint = "SendMessageW", CharSet = CharSet.Unicode)] static extern IntPtr SendText(IntPtr window, uint message, IntPtr w, string text);
        [DllImport("user32.dll", EntryPoint = "SendMessageW")] static extern IntPtr SendRange(IntPtr window, uint message, IntPtr w, ref FormatRange range);

        const int FormatSize = 116; // CHARFORMAT2W

        static void SetFace(IntPtr window, string face)
        {
            IntPtr f = Marshal.AllocHGlobal(FormatSize); Marshal.Copy(new byte[FormatSize], 0, f, FormatSize);
            Marshal.WriteInt32(f, 0, FormatSize); Marshal.WriteInt32(f, 4, unchecked((int)0xA0000000)); // CFM_FACE, CFM_SIZE
            Marshal.WriteInt32(f, 12, 240);
            Marshal.Copy(face.ToCharArray(), 0, new IntPtr(f.ToInt64() + 26), face.Length);
            SendMessageW(window, 0x444, IntPtr.Zero, f); // EM_SETCHARFORMAT, default format
            Marshal.FreeHGlobal(f);
        }
        static string FaceAt(IntPtr window, int from, int to)
        {
            SendMessageW(window, 0xB1, new IntPtr(from), new IntPtr(to)); // EM_SETSEL
            IntPtr f = Marshal.AllocHGlobal(FormatSize); Marshal.Copy(new byte[FormatSize], 0, f, FormatSize); Marshal.WriteInt32(f, 0, FormatSize);
            SendMessageW(window, 0x43A, new IntPtr(1), f); // EM_GETCHARFORMAT, selection
            string face = Marshal.PtrToStringUni(new IntPtr(f.ToInt64() + 26)); Marshal.FreeHGlobal(f); return face;
        }

        public static void Measure(string text, string face)
        {
            if (LoadLibraryW("msftedit.dll") == IntPtr.Zero) throw new Exception("msftedit.dll error " + Marshal.GetLastWin32Error());
            foreach (string way in new[] { "set text", "typed" })
            {
                IntPtr window = CreateWindowExW(0, "RICHEDIT50W", "", 0x80000004, 0, 0, 400, 200, IntPtr.Zero, IntPtr.Zero, IntPtr.Zero, IntPtr.Zero);
                if (window == IntPtr.Zero) throw new Exception("CreateWindowEx error " + Marshal.GetLastWin32Error());
                SetFace(window, face);
                string all = "ab" + text;
                if (way == "set text") SendText(window, 0x0C, IntPtr.Zero, all); // WM_SETTEXT
                else foreach (char c in all) SendMessageW(window, 0x102, new IntPtr(c), new IntPtr(1)); // WM_CHAR
                int length = SendMessageW(window, 0x0E, IntPtr.Zero, IntPtr.Zero).ToInt32();
                var faces = new List<string>();
                for (int i = 2; i + 1 < length; i += 2) faces.Add(i + ":" + FaceAt(window, i, i + 2));
                Report.Line("RichEdit-charformat", "base=" + face + " | way=" + way + " | picked=" + string.Join(" ; ", faces.ToArray()) + " | detail=length " + length + " Latin letters " + FaceAt(window, 0, 2));

                IntPtr dc = Gdi.CreateEnhMetaFileW(IntPtr.Zero, null, IntPtr.Zero, null);
                var page = new Gdi.Rect { Right = 8000, Bottom = 4000 };
                var range = new FormatRange { Dc = dc, Target = dc, Area = page, Page = page, Min = 0, Max = -1 };
                long done = SendRange(window, 0x439, new IntPtr(1), ref range).ToInt64(); // EM_FORMATRANGE
                SendMessageW(window, 0x439, IntPtr.Zero, IntPtr.Zero);
                Report.Line("RichEdit-drawn", "base=" + face + " | way=" + way + " | picked=" + Gdi.Records(Gdi.CloseEnhMetaFile(dc)) + " | detail=characters formatted " + done);
                DestroyWindow(window);
            }
        }
    }

    public static class Run
    {
        public static void SetPrefix(string prefix) { Report.Prefix = prefix; }
    }
}
'@

[FontChoice.Run]::SetPrefix($Prefix)

# A system that fails says so in its own line, and the others are still measured.
function Measure-System([string]$Name, [scriptblock]$Block) {
  try { & $Block } catch {
    $e = $_.Exception; while ($e.InnerException) { $e = $e.InnerException }
    Write-Result $Name "FAILED | $($e.GetType().Name): $($e.Message -replace '\s+', ' ')"
  }
}

$codes = [uint32[]](0x10D00, 0x10D01, 0x10D22)
$text = -join ($codes | ForEach-Object { [char]::ConvertFromUtf32([int]$_) })
$bases = 'Segoe UI', 'Calibri', 'Arial', 'Times New Roman'

$v = Get-ItemProperty $FontKey
Write-Result 'machine' "product=$($v.ProductName) $($v.DisplayVersion) | build=$($v.CurrentBuild).$($v.UBR) | architecture=$env:PROCESSOR_ARCHITECTURE | 64-bit process=$([Environment]::Is64BitProcess) | PowerShell=$($PSVersionTable.PSVersion) | process=$PID"
foreach ($file in 'dwrite.dll', 'usp10.dll', 'gdi32full.dll', 'msftedit.dll') {
  $i = (Get-Item "$env:windir\System32\$file").VersionInfo
  Write-Result 'machine' "file=$file | version=$($i.FileMajorPart).$($i.FileMinorPart).$($i.FileBuildPart).$($i.FilePrivatePart)"
}

Measure-System 'registry' {
  $link = Get-Item $LinkKey
  foreach ($n in 'Segoe UI', 'Tahoma', 'Microsoft Sans Serif', 'Calibri', 'Arial', 'Times New Roman') { Write-Result 'registry' "SystemLink[$n]=$(@($link.GetValue($n)) -join ' ; ')" }
  $subs = Get-Item "$FontKey\FontSubstitutes"
  foreach ($n in $subs.GetValueNames()) { Write-Result 'registry' "FontSubstitutes[$n]=$($subs.GetValue($n))" }
  if (Test-Path $SurrogateKey) {
    foreach ($k in @(Get-Item $SurrogateKey) + @(Get-ChildItem $SurrogateKey -Recurse)) {
      $names = @($k.GetValueNames())
      if (-not $names.Count) { Write-Result 'registry' "$($k.Name -replace '^.*LanguagePack\\') has no values" }
      foreach ($n in $names) { Write-Result 'registry' "$($k.Name -replace '^.*LanguagePack\\')[$n]=$($k.GetValue($n))" }
    }
  } else { Write-Result 'registry' 'LanguagePack\SurrogateFallback is absent' }
  $fonts = Get-Item "$FontKey\Fonts"
  foreach ($n in @($fonts.GetValueNames() | Where-Object { $_ -match 'RLI|Rohingya' })) { Write-Result 'registry' "Fonts[$n]=$($fonts.GetValue($n))" }
}

$script:covering = @('RLI Sans')
$script:dw = $null
Measure-System 'DirectWrite' { $script:dw = New-Object FontChoice.DirectWrite }
if ($dw) {
  Measure-System 'installed-fonts' { $script:covering = $dw.Covering($codes[0]) }
  foreach ($base in $bases) {
    foreach ($locale in 'en-us', 'rhg') {
      Measure-System 'DirectWrite-MapCharacters' { $dw.Fallback($text, $base, $locale) }
      Measure-System 'DirectWrite-TextLayout' { $dw.Layout($text, $base, $locale) }
    }
  }
}

Measure-System 'WPF' {
  Add-Type -AssemblyName PresentationCore, PresentationFramework, WindowsBase
  function Get-GlyphRuns($Drawing) {
    if ($Drawing -is [Windows.Media.DrawingGroup]) { foreach ($d in $Drawing.Children) { Get-GlyphRuns $d } }
    elseif ($Drawing -is [Windows.Media.GlyphRunDrawing]) { $Drawing.GlyphRun }
  }
  foreach ($base in $bases) {
    $formatted = New-Object Windows.Media.FormattedText $text, ([Globalization.CultureInfo]::GetCultureInfo('en-US')), 'LeftToRight', (New-Object Windows.Media.Typeface $base), 20.0, ([Windows.Media.Brushes]::Black), 1.0
    $group = New-Object Windows.Media.DrawingGroup
    $context = $group.Open(); $context.DrawText($formatted, (New-Object Windows.Point 0, 0)); $context.Close()
    $runs = @(Get-GlyphRuns $group | ForEach-Object { "$(@($_.GlyphTypeface.FamilyNames.Values)[0]) glyphs=$(@($_.GlyphIndices | ForEach-Object { $_.ToString('X4') }) -join ',') level=$($_.BidiLevel)" })
    Write-Result 'WPF' "base=$base | locale=en-us | picked=$($runs -join ' ; ')"
  }
}

# Checks of the measurement itself: the same calls with the font named outright, and with scripts whose answer is known.
if ($dw) {
  Measure-System 'check-script-names' {
    foreach ($c in @(0x61, 'Latn'), @(0x628, 'Arab'), @(0x10F00, 'Sogo'), @(0x10F30, 'Sogd'), @(0x1E900, 'Adlm'), @(0x10D00, 'Rohg'), @(0x10D22, 'Rohg')) {
      $dw.Script([char]::ConvertFromUtf32($c[0]), "$($c[1]) U+$($c[0].ToString('X'))")
    }
  }
  Measure-System 'DirectWrite-TextLayout' { $dw.Layout($text, 'RLI Sans', 'rhg') }
}
Measure-System 'check-plane-2' {
  $plane2 = [char]::ConvertFromUtf32(0x20000) + [char]::ConvertFromUtf32(0x20001) + [char]::ConvertFromUtf32(0x20002)
  $names = @((New-Object Drawing.Text.InstalledFontCollection).Families | ForEach-Object { $_.Name } | Where-Object { $_ -match 'ExtB|ExtG' })
  Write-Result 'check-plane-2' "installed=$($names -join '; ') | the next lines are for U+20000 U+20001 U+20002"
  [FontChoice.Gdi]::Metafile($plane2, 'Segoe UI')
}

foreach ($base in $bases + 'RLI Sans') {
  Measure-System 'GDI-coverage' { [FontChoice.Gdi]::Coverage($text, $base) }
  Measure-System 'GDI-metafile' { [FontChoice.Gdi]::Metafile($text, $base) }
  Measure-System 'GDI-pixels' { [FontChoice.Gdi]::Pixels($text, $base, [string[]]$covering) }
  Measure-System 'RichEdit' { [FontChoice.RichEdit]::Measure($text, $base) }
}

foreach ($font in @(@('RLI Sans', 'Segoe UI') + $covering | Select-Object -Unique)) {
  Measure-System 'GDI-picture' { if ($font -in $covering) { [FontChoice.Gdi]::Picture($text, $font) } }
  Measure-System 'Uniscribe-shaping' { [FontChoice.Gdi]::Shape($text, $font) }
  if ($dw) { Measure-System 'DirectWrite-shaping' { $dw.Shape($text, $codes, $font, 'rhg') } }
}
Write-Result 'end' 'all systems were asked'
