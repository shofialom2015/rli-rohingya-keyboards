# Which font Windows draws Rohingya letters with, in each of its text systems.
#
#   -Step measure   reads only; every result is one line that starts with "FONT-CHOICE |"
#   -Step apply     one trial, for throwaway machines only:
#                     link           font linking (SystemLink) on the fonts that Windows was measured to fall back to
#                     per-user-font  RLI Sans installed for the current user only, as "Install" in Explorer does
#                     control        nothing
#   -Step session   signs a second local user in through Remote Desktop to this same machine, so that Windows makes a
#                   new session, and measures there
#
# Start each step in its own process: the text systems keep what they read at the first use.
param(
  [ValidateSet('measure', 'apply', 'session')][string]$Step = 'measure',
  [string]$Phase = 'A',
  [ValidateSet('control', 'link', 'per-user-font')][string]$Trial = 'control',
  [string]$Os = $env:MATRIX_OS
)

$ErrorActionPreference = 'Stop'
[Console]::OutputEncoding = New-Object Text.UTF8Encoding $false

$FontKey = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
$LinkKey = "$FontKey\FontLink\SystemLink"
$Prefix = "FONT-CHOICE | os=$Os | phase=$Phase | trial=$Trial"

function Write-Result([string]$System, [string]$Text) { [Console]::WriteLine("$Prefix | system=$System | $Text") }

if ($Step -ne 'measure' -and $env:GITHUB_ACTIONS -ne 'true') { throw 'The trials change machine settings and run on throwaway machines only.' }

if ($Step -eq 'apply') {
  switch ($Trial) {
    'link' {
      # Georgia with Segoe UI Symbol is the check: its answer is known, so it shows when a new link is in force.
      $links = @(
        @('Microsoft Sans Serif', 'RLISans-Regular.ttf,RLI Sans'), @('Calibri', 'RLISans-Regular.ttf,RLI Sans'),
        @('Segoe UI', 'RLISans-Regular.ttf,RLI Sans'), @('Georgia', 'SEGUISYM.TTF,Segoe UI Symbol'))
      foreach ($link in $links) {
        $now = @((Get-Item $LinkKey).GetValue($link[0]) | Where-Object { $_ }) + $link[1]
        Set-ItemProperty $LinkKey -Name $link[0] -Type MultiString -Value ([string[]]$now)
        Write-Result 'trial' "applied=SystemLink[$($link[0])] | now=$(@((Get-Item $LinkKey).GetValue($link[0])) -join ' ; ')"
      }
    }
    'per-user-font' {
      $folder = "$env:LOCALAPPDATA\Microsoft\Windows\Fonts"
      New-Item $folder -ItemType Directory -Force | Out-Null
      $file = "$folder\RLISans-Regular.ttf"
      Copy-Item "$PSScriptRoot\..\..\fonts\RLISans-Regular.ttf" $file
      $userFonts = 'HKCU:\Software\Microsoft\Windows NT\CurrentVersion\Fonts'
      if (-not (Test-Path $userFonts)) { New-Item $userFonts -Force | Out-Null }
      Set-ItemProperty $userFonts -Name 'RLI Sans (TrueType)' -Value $file
      Add-Type -Namespace FontChoice -Name Installer -MemberDefinition @"
[DllImport("gdi32.dll", CharSet = CharSet.Unicode)] public static extern int AddFontResourceW(string file);
[DllImport("user32.dll")] public static extern IntPtr SendMessageTimeoutW(IntPtr window, uint message, IntPtr w, IntPtr l, uint flags, uint timeout, out IntPtr result);
"@
      $added = [FontChoice.Installer]::AddFontResourceW($file)
      $answer = [IntPtr]::Zero
      [void][FontChoice.Installer]::SendMessageTimeoutW([IntPtr]0xFFFF, 0x1D, [IntPtr]::Zero, [IntPtr]::Zero, 2, 2000, [ref]$answer) # WM_FONTCHANGE
      Write-Result 'trial' "applied=font for this user only | file=$file | fonts added=$added"
    }
    'control' { Write-Result 'trial' 'applied=nothing' }
  }
  return
}

if ($Step -eq 'session') {
  $user = 'fontprobe'
  $folder = "$env:SystemDrive\font-probe"
  $output = "$folder\output.txt"
  New-Item $folder -ItemType Directory -Force | Out-Null
  & icacls $folder /grant '*S-1-5-32-545:(OI)(CI)M' | Out-Null
  Copy-Item $PSCommandPath "$folder\font-choice.ps1" -Force
  Remove-Item $output, "$folder\done.txt" -ErrorAction SilentlyContinue

  $word = 'Fp1!' + [Guid]::NewGuid().ToString('N').Substring(0, 20)
  $secret = ConvertTo-SecureString $word -AsPlainText -Force
  New-LocalUser $user -Password $secret -PasswordNeverExpires | Out-Null
  foreach ($group in 'S-1-5-32-545', 'S-1-5-32-555') { Add-LocalGroupMember -SID $group -Member $user -ErrorAction SilentlyContinue }

  $command = "/c powershell -NoProfile -ExecutionPolicy Bypass -File $folder\font-choice.ps1 -Step measure -Phase $Phase -Trial $Trial -Os $Os > $output 2>&1 & echo done > $folder\done.txt"
  $action = New-ScheduledTaskAction -Execute cmd.exe -Argument $command
  $trigger = New-ScheduledTaskTrigger -AtLogOn -User "$env:COMPUTERNAME\$user"
  $principal = New-ScheduledTaskPrincipal -UserId "$env:COMPUTERNAME\$user" -LogonType Interactive
  Register-ScheduledTask -TaskName $user -Action $action -Trigger $trigger -Principal $principal -Force | Out-Null

  Set-ItemProperty 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server' -Name fDenyTSConnections -Value 0
  Start-Service TermService
  $client = 'HKCU:\Software\Microsoft\Terminal Server Client'
  if (-not (Test-Path $client)) { New-Item $client -Force | Out-Null }
  Set-ItemProperty $client -Name AuthenticationLevelOverride -Type DWord -Value 0
  & cmdkey /generic:TERMSRV/127.0.0.2 "/user:$env:COMPUTERNAME\$user" "/pass:$word" | Out-Null
  Start-Sleep -Seconds 5
  Write-Result 'session' "this process is in session $([Diagnostics.Process]::GetCurrentProcess().SessionId)"
  $viewer = Start-Process mstsc.exe -ArgumentList '/v:127.0.0.2', '/w:1024', '/h:768' -PassThru
  for ($i = 0; $i -lt 48 -and -not (Test-Path "$folder\done.txt"); $i++) { Start-Sleep -Seconds 5 }
  & quser 2>&1 | ForEach-Object { Write-Result 'session' "quser: $_" }
  if (Test-Path $output) { Get-Content $output -Encoding UTF8 | ForEach-Object { [Console]::WriteLine($_) } }
  if (-not (Test-Path "$folder\done.txt")) {
    Write-Result 'session' "viewer exit code=$(if ($viewer.HasExited) { $viewer.ExitCode }) | other viewers=$(@(Get-Process mstsc -ErrorAction SilentlyContinue | ForEach-Object { "$($_.Id) [$($_.MainWindowTitle)]" }) -join ', ') | remote desktop service=$((Get-Service TermService).Status) | port 3389 open=$(@(Get-NetTCPConnection -LocalPort 3389 -State Listen -ErrorAction SilentlyContinue).Count -gt 0)"
    Get-WinEvent -LogName 'Microsoft-Windows-TerminalServices-RDPClient/Operational' -MaxEvents 6 -ErrorAction SilentlyContinue | ForEach-Object { Write-Result 'session' "viewer event $($_.Id): $(($_.Message -split "`r?`n")[0])" }
    Write-Result 'session' "FAILED | no result from a new session | viewer running=$(-not $viewer.HasExited) window=[$((Get-Process -Id $viewer.Id -ErrorAction SilentlyContinue).MainWindowTitle)] task result=$((Get-ScheduledTaskInfo $user).LastTaskResult)"
    Get-WinEvent -LogName 'Microsoft-Windows-TerminalServices-LocalSessionManager/Operational' -MaxEvents 6 -ErrorAction SilentlyContinue | ForEach-Object { Write-Result 'session' "event $($_.Id): $(($_.Message -split "`r?`n")[0])" }
    Get-WinEvent -FilterHashtable @{ LogName = 'Security'; Id = 4625 } -MaxEvents 2 -ErrorAction SilentlyContinue | ForEach-Object { Write-Result 'session' "sign-in refused at $($_.TimeCreated.ToString('HH:mm:ss')): $((($_.Message -split "`r?`n") | Select-String 'Status|Reason|Account Name') -join ' ')" }
  }
  if (-not $viewer.HasExited) { Stop-Process -Id $viewer.Id -Force }
  & cmdkey /delete:TERMSRV/127.0.0.2 | Out-Null
  Disable-LocalUser $user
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
        public delegate void RunDrawer(float x, float y, int mode, ref GlyphRun run);
        public RunDrawer Draw;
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
            if (Draw != null) Draw(x, y, mode, ref run);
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

        // Each code point on its own, written as ranges that got the same answer.
        public void Block(int first, int last, string family, string locale)
        {
            IntPtr fallback; Check(At<GetObject>(factory, 26)(factory, out fallback), "GetSystemFontFallback");
            string answer = null; int from = first;
            for (int c = first; c <= last + 1; c++)
            {
                string now = null;
                if (c <= last)
                {
                    uint mapped; IntPtr font; float scale; string one = char.ConvertFromUtf32(c);
                    Check(At<MapCharacters>(fallback, 3)(fallback, new TextSource(one, locale), 0, (uint)one.Length, IntPtr.Zero, family, 400, 0, 5, out mapped, out font, out scale), "MapCharacters");
                    now = "picked=" + (font == IntPtr.Zero ? "(none)" : FamilyOfFont(font)) + " | mappedLength=" + mapped + " of " + one.Length + " scale " + scale;
                }
                if (answer != null && now != answer)
                {
                    Report.Line("DirectWrite-block", "base=" + family + " | locale=" + locale + " | range=U+" + from.ToString("X") + "-U+" + (c - 1).ToString("X") + " | " + answer);
                    from = c;
                }
                answer = now;
            }
        }

        delegate int CreateTarget(IntPtr self, IntPtr dc, uint width, uint height, out IntPtr target);
        delegate int DrawRun(IntPtr self, float x, float y, int mode, ref GlyphRun run, IntPtr parameters, uint color, IntPtr box);
        delegate IntPtr GetDc(IntPtr self);

        // Draws the layout into a bitmap of DirectWrite's own and copies that to the given device context.
        public void DrawTo(IntPtr dc, int width, int height, string text, string family)
        {
            IntPtr interop, target, parameters, format, layout;
            Check(At<GetObject>(factory, 17)(factory, out interop), "GetGdiInterop");
            Check(At<CreateTarget>(interop, 7)(interop, IntPtr.Zero, (uint)width, (uint)height, out target), "CreateBitmapRenderTarget");
            Check(At<GetObject>(factory, 10)(factory, out parameters), "CreateRenderingParams");
            Check(At<CreateFormat>(factory, 15)(factory, family, IntPtr.Zero, 400, 0, 5, 24f, "en-us", out format), "CreateTextFormat");
            Check(At<CreateLayout>(factory, 18)(factory, text, (uint)text.Length, format, width - 20f, height, out layout), "CreateTextLayout");
            var reader = new RunReader(this);
            reader.Draw = delegate(float x, float y, int mode, ref GlyphRun run)
            {
                Check(At<DrawRun>(target, 3)(target, x, y, mode, ref run, parameters, 0xFFFFFF, IntPtr.Zero), "DrawGlyphRun");
            };
            Check(At<DrawLayout>(layout, 58)(layout, IntPtr.Zero, reader, 10, 10), "Draw");
            Gdi.BitBlt(dc, 0, 0, width, height, At<GetDc>(target, 4)(target), 0, 0, 0xCC0020);
        }

        // The single form of each letter, before any joining; null when the font is not installed.
        public ushort[] Unshaped(string text, string family)
        {
            IntPtr font = FontOf(family); if (font == IntPtr.Zero) return null;
            var codes = new List<uint>();
            for (int i = 0; i < text.Length; i += char.IsSurrogatePair(text, i) ? 2 : 1) codes.Add((uint)char.ConvertToUtf32(text, i));
            return Nominal(FaceOf(font), codes.ToArray());
        }

        public string[] Runs(string text, string family, string locale)
        {
            IntPtr format, layout;
            Check(At<CreateFormat>(factory, 15)(factory, family, IntPtr.Zero, 400, 0, 5, 20f, locale, out format), "CreateTextFormat");
            Check(At<CreateLayout>(factory, 18)(factory, text, (uint)text.Length, format, 1000f, 200f, out layout), "CreateTextLayout");
            var reader = new RunReader(this);
            Check(At<DrawLayout>(layout, 58)(layout, IntPtr.Zero, reader, 0, 0), "Draw");
            return reader.Runs.ToArray();
        }

        public void Layout(string text, string family, string locale)
        {
            Report.Line("DirectWrite-TextLayout", "base=" + family + " | locale=" + locale + " | picked=" + string.Join(" ; ", Runs(text, family, locale)));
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
        [DllImport("gdi32.dll")] static extern uint GetFontData(IntPtr dc, uint table, uint offset, [Out] byte[] data, uint size);
        [DllImport("gdi32.dll")] internal static extern bool BitBlt(IntPtr to, int x, int y, int width, int height, IntPtr from, int fromX, int fromY, uint operation);
        [DllImport("user32.dll", CharSet = CharSet.Unicode, SetLastError = true)] static extern IntPtr CreateWindowExW(uint ex, string cls, string name, uint style, int x, int y, int w, int h, IntPtr parent, IntPtr menu, IntPtr instance, IntPtr param);
        [DllImport("user32.dll")] static extern bool DestroyWindow(IntPtr window);
        [DllImport("user32.dll")] static extern IntPtr SendMessageW(IntPtr window, uint message, IntPtr w, IntPtr l);
        [DllImport("user32.dll", EntryPoint = "SendMessageW", CharSet = CharSet.Unicode)] static extern IntPtr SendText(IntPtr window, uint message, IntPtr w, string text);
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
        const int Width = 500, Height = 80;

        static IntPtr MakeFont(string face) { return CreateFontW(-24, 0, 0, 0, 400, 0, 0, 0, 1, 0, 0, 3, 0, face); }

        static int Draw(IntPtr dc, string api, string text, int x, int y)
        {
            if (api == "ExtTextOut without Uniscribe") return ExtTextOutW(dc, x, y, 0x1000, IntPtr.Zero, text, (uint)text.Length, IntPtr.Zero) ? 0 : -1; // ETO_IGNORELANGUAGE
            if (api == "Edit control") return DrawEdit(dc, text);
            if (api == "RichEdit") return RichEdit.DrawTo(dc, Width, Height, text, CurrentFace);
            if (api == "DirectWrite") { DirectWriteForDrawing.DrawTo(dc, Width, Height, text, CurrentFace); return 0; }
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

        public static DirectWrite DirectWriteForDrawing;
        static string CurrentFace;

        internal static void WhitePaper(IntPtr dc)
        {
            BitBlt(dc, 0, 0, Width, Height, IntPtr.Zero, 0, 0, 0xFF0062); // WHITENESS
            SetTextColor(dc, 0); SetBkMode(dc, 2);
        }

        // USER32's own edit control, asked to paint into the bitmap.
        static int DrawEdit(IntPtr dc, string text)
        {
            // It paints only when it is shown, so it stands in a parent that is placed beyond the edge of the screen.
            IntPtr parent = CreateWindowExW(0x08000080, "STATIC", "", 0x90000000, -3000, -3000, Width, Height, IntPtr.Zero, IntPtr.Zero, IntPtr.Zero, IntPtr.Zero); // WS_EX_NOACTIVATE, WS_EX_TOOLWINDOW, WS_POPUP, WS_VISIBLE
            IntPtr window = CreateWindowExW(0, "EDIT", "", 0x50000080, 0, 0, Width, Height, parent, IntPtr.Zero, IntPtr.Zero, IntPtr.Zero); // WS_CHILD, WS_VISIBLE, ES_AUTOHSCROLL
            if (window == IntPtr.Zero) throw new Exception("CreateWindowEx EDIT error " + Marshal.GetLastWin32Error());
            IntPtr font = MakeFont(CurrentFace);
            SendMessageW(window, 0x30, font, IntPtr.Zero);          // WM_SETFONT
            SendText(window, 0x0C, IntPtr.Zero, text);              // WM_SETTEXT
            WhitePaper(dc);
            SendMessageW(window, 0x318, dc, new IntPtr(4));         // WM_PRINTCLIENT, PRF_CLIENT
            DestroyWindow(parent); DeleteObject(font);
            return 0;
        }

        static string Hash(string[] ink)
        {
            uint h = 2166136261; foreach (char c in string.Join("\n", ink)) h = unchecked((h ^ c) * 16777619); return h.ToString("X8");
        }

        // What one way of drawing used for a text: the font that was selected, and the glyph numbers in it.
        class Evidence
        {
            public string Selected = "(unknown)", Glyphs = "", Joining = "not known"; public bool Real;
            public override string ToString() { return "selected=" + Selected + " glyphs=" + Glyphs + " joining=" + Joining; }
        }

        static Evidence EvidenceFor(string api, string text, string face)
        {
            var e = new Evidence(); var glyphs = new List<ushort>(); var fonts = new List<string>();
            if (api == "DirectWrite")
            {
                foreach (string run in DirectWriteForDrawing.Runs(text, face, "en-us")) Take(run.Substring(0, run.IndexOf(" level=")), fonts, glyphs);
            }
            else
            {
                // The fonts are those recorded in a metafile while the text is drawn. RichEdit records its glyph numbers as well.
                IntPtr dc = CreateEnhMetaFileW(IntPtr.Zero, null, IntPtr.Zero, null), font = MakeFont(face), old = SelectObject(dc, font);
                CurrentFace = face;
                Draw(dc, api == "ScriptString" ? "ScriptString-EMF" : api, text, 10, 10);
                SelectObject(dc, old); DeleteObject(font);
                string records = Records(CloseEnhMetaFile(dc)); records = records.Substring(0, records.IndexOf(" | fonts created="));
                foreach (string record in records.Split(new[] { " ; " }, StringSplitOptions.None))
                    if (!record.EndsWith("characters=0020") && record != "(no text record)") Take(record, fonts, glyphs);
                if (glyphs.Count == 0 && fonts.Count > 0)
                {
                    // GDI records characters, so the glyph numbers come from Uniscribe (or plain GDI) with the font that was recorded last.
                    string used = api == "ExtTextOut" ? RecordedFallback(text, face) : fonts[fonts.Count - 1];
                    fonts.Clear(); fonts.Add(Realized(used));
                    glyphs.AddRange(api == "ExtTextOut without Uniscribe" ? PlainGlyphs(text, used) : ShapedGlyphs(text, used));
                }
            }
            if (fonts.Count == 0) return e;
            e.Selected = string.Join("+", fonts.ToArray()); e.Glyphs = Report.Hex(glyphs.ToArray(), glyphs.Count);
            e.Real = glyphs.Count > 0 && !glyphs.Contains(0) && !glyphs.Contains(0xFFFF);
            if (e.Real && fonts.Count == 1 && DirectWriteForDrawing != null)
            {
                ushort[] plain = DirectWriteForDrawing.Unshaped(text, fonts[0]);
                if (plain != null)
                {
                    var left = new List<ushort>(plain); foreach (ushort g in glyphs) left.Remove(g);
                    e.Joining = left.Count == 0 ? "none, every glyph is the single form" : left.Count + " of " + plain.Length + " glyphs in a joined form";
                }
            }
            return e;
        }

        static void Take(string record, List<string> fonts, List<ushort> glyphs)
        {
            int at = record.LastIndexOf(' '); string face = record.Substring(0, at), rest = record.Substring(at + 1);
            if (!fonts.Contains(face)) fonts.Add(face);
            if (!rest.StartsWith("glyphs=") || rest.Length == 7) return;
            foreach (string g in rest.Substring(7).Split(',')) glyphs.Add(Convert.ToUInt16(g, 16));
        }

        // ExtTextOut records its text once under the requested font; the font that Uniscribe falls back to is read from ScriptString.
        static string RecordedFallback(string text, string face)
        {
            IntPtr dc = CreateEnhMetaFileW(IntPtr.Zero, null, IntPtr.Zero, null), font = MakeFont(face), old = SelectObject(dc, font);
            Draw(dc, "ScriptString-EMF", text, 10, 10);
            SelectObject(dc, old); DeleteObject(font);
            string records = Records(CloseEnhMetaFile(dc)); records = records.Substring(0, records.IndexOf(" | fonts created="));
            string last = records.Substring(records.LastIndexOf(" ; ") < 0 ? 0 : records.LastIndexOf(" ; ") + 3);
            return last.Substring(0, last.LastIndexOf(' '));
        }

        static string Realized(string face)
        {
            IntPtr dc = CreateCompatibleDC(IntPtr.Zero), font = MakeFont(face), old = SelectObject(dc, font);
            var name = new StringBuilder(64); GetTextFaceW(dc, 64, name);
            SelectObject(dc, old); DeleteObject(font); DeleteDC(dc); return name.ToString();
        }

        static ushort[] PlainGlyphs(string text, string face)
        {
            IntPtr dc = CreateCompatibleDC(IntPtr.Zero), font = MakeFont(face), old = SelectObject(dc, font);
            var glyphs = new ushort[text.Length]; GetGlyphIndicesW(dc, text, text.Length, glyphs, 1);
            SelectObject(dc, old); DeleteObject(font); DeleteDC(dc); return glyphs;
        }

        static ushort[] ShapedGlyphs(string text, string face)
        {
            var items = new ScriptItem[32]; var tags = new uint[32]; int found; var all = new List<ushort>();
            if (ScriptItemizeOpenType(text, text.Length, 31, IntPtr.Zero, IntPtr.Zero, items, tags, out found) < 0) return new ushort[0];
            IntPtr dc = CreateCompatibleDC(IntPtr.Zero), font = MakeFont(face), old = SelectObject(dc, font), cache = IntPtr.Zero;
            for (int i = 0; i < found; i++)
            {
                int from = items[i].Position, n = items[i + 1].Position - from, count, max = 2 * n + 16;
                uint analysis = items[i].Analysis | (uint)items[i].State << 16; var glyphs = new ushort[max];
                if (ScriptShapeOpenType(dc, ref cache, ref analysis, tags[i], 0, IntPtr.Zero, IntPtr.Zero, 0, text.Substring(from, n), n, max, new ushort[max], new ushort[max], glyphs, new uint[max], out count) < 0) { all.Add(0); continue; }
                for (int j = 0; j < count; j++) all.Add(glyphs[j]);
            }
            ScriptFreeCache(ref cache); SelectObject(dc, old); DeleteObject(font); DeleteDC(dc); return all.ToArray();
        }

        // The pass line. The font asked for by name is the measure, and it counts only when it is proven to have drawn:
        // its own name selected, no missing glyph, and ink. A pass is that font selected, and the same picture.
        public static void Rendered(string name, string text, string face, string wanted)
        {
            foreach (string api in new[] { "DirectWrite", "ExtTextOut", "DrawText", "ScriptString", "ExtTextOut without Uniscribe", "Edit control", "RichEdit" })
            {
                if (api == "DirectWrite" && DirectWriteForDrawing == null) continue;
                string a = api;
                try
                {
                    string[] ink = Ink(face, dc => Draw(dc, a, text, 10, 10));
                    Evidence used = EvidenceFor(api, text, face);
                    string verdict = "";
                    if (!string.IsNullOrEmpty(wanted))
                    {
                        string[] right = Ink(wanted, dc => Draw(dc, a, text, 10, 10));
                        Evidence measure = EvidenceFor(api, text, wanted);
                        bool proven = measure.Selected == wanted && measure.Real && right.Length > 0;
                        bool same = string.Join("\n", ink) == string.Join("\n", right);
                        verdict = " | result=" + (!proven ? "NO MEASURE, " + wanted + " by name did not draw"
                            : ink.Length == 0 ? "FAIL, nothing drawn" : !used.Real ? "FAIL, missing letters" : used.Selected != wanted ? "FAIL, another font" : same ? "PASS" : "FAIL, another picture")
                            + " | by name: " + measure + " picture=" + Size(right) + " " + Hash(right);
                    }
                    Report.Line("rendered", "text=" + name + " | way=" + api + " | requested=" + face + " | " + used + " | picture=" + Size(ink) + " " + Hash(ink) + verdict);
                }
                catch (Exception e) { Report.Line("rendered", "text=" + name + " | way=" + api + " | requested=" + face + " | FAILED | " + e.Message); }
            }
        }

        public static void Picture(string name, string api, string text, string face)
        {
            foreach (string row in Ink(face, dc => Draw(dc, api, text, 10, 10))) Report.Line("picture", "text=" + name + " | way=" + api + " | base=" + face + " | " + row);
        }

        // The ink of the drawn text, cut to its own box, one string for each row.
        static string[] Ink(string face, Action<IntPtr> draw)
        {
            IntPtr dc = CreateCompatibleDC(IntPtr.Zero), bits, font = MakeFont(face);
            var info = new BitmapInfo { Size = 40, Width = Width, Height = -Height, Planes = 1, BitCount = 32 };
            IntPtr bitmap = CreateDIBSection(dc, ref info, 0, out bits, IntPtr.Zero, 0);
            IntPtr oldBitmap = SelectObject(dc, bitmap), oldFont = SelectObject(dc, font);
            SetTextColor(dc, 0xFFFFFF); SetBkMode(dc, 1);
            CurrentFace = face;
            draw(dc);
            GdiFlush();
            var p = new int[Width * Height]; Marshal.Copy(bits, p, 0, p.Length);
            SelectObject(dc, oldBitmap); SelectObject(dc, oldFont); DeleteObject(bitmap); DeleteObject(font); DeleteDC(dc);
            int paper = p[p.Length - 1] & 0xFFFFFF; // the last corner is never written on
            int left = Width, right = -1, top = Height, bottom = -1;
            for (int i = 0; i < p.Length; i++)
                if ((p[i] & 0xFFFFFF) != paper)
                {
                    left = Math.Min(left, i % Width); right = Math.Max(right, i % Width); top = Math.Min(top, i / Width); bottom = Math.Max(bottom, i / Width);
                }
            var rows = new List<string>();
            for (int y = top; y <= bottom; y++)
            {
                var row = new StringBuilder();
                for (int x = left; x <= right; x++) row.Append((p[y * Width + x] & 0xFFFFFF) != paper ? '#' : '.');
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

        // The script tags of the font's own substitution table (GSUB).
        public static void ScriptsOf(string face, string[] asked)
        {
            IntPtr dc = CreateCompatibleDC(IntPtr.Zero), font = MakeFont(face), old = SelectObject(dc, font);
            uint table = BitConverter.ToUInt32(Encoding.ASCII.GetBytes("GSUB"), 0), size = GetFontData(dc, table, 0, null, 0);
            var tags = new List<string>();
            if (size != uint.MaxValue)
            {
                var b = new byte[size]; GetFontData(dc, table, 0, b, size);
                int list = b[4] << 8 | b[5], count = b[list] << 8 | b[list + 1];
                for (int i = 0; i < count; i++) tags.Add(Encoding.ASCII.GetString(b, list + 2 + 6 * i, 4));
            }
            var answers = new List<string>(); foreach (string t in asked) answers.Add(t + "=" + tags.Contains(t));
            Report.Line("font-scripts", "font=" + face + " | scripts in GSUB=" + tags.Count + " | " + string.Join(" | ", answers.ToArray()));
            SelectObject(dc, old); DeleteObject(font); DeleteDC(dc);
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

        static IntPtr Create()
        {
            if (LoadLibraryW("msftedit.dll") == IntPtr.Zero) throw new Exception("msftedit.dll error " + Marshal.GetLastWin32Error());
            IntPtr window = CreateWindowExW(0, "RICHEDIT50W", "", 0x80000004, 0, 0, 500, 200, IntPtr.Zero, IntPtr.Zero, IntPtr.Zero, IntPtr.Zero);
            if (window == IntPtr.Zero) throw new Exception("CreateWindowEx error " + Marshal.GetLastWin32Error());
            return window;
        }

        // Ordinary drawing of the control's text, at 96 dots to the inch.
        internal static int DrawTo(IntPtr dc, int width, int height, string text, string face)
        {
            IntPtr window = Create(); SetFace(window, face);
            SendText(window, 0x0C, IntPtr.Zero, text);
            var page = new Gdi.Rect { Right = width * 15, Bottom = height * 15 };
            var range = new FormatRange { Dc = dc, Target = dc, Area = page, Page = page, Min = 0, Max = -1 };
            Gdi.WhitePaper(dc);
            SendRange(window, 0x439, new IntPtr(1), ref range);
            SendMessageW(window, 0x439, IntPtr.Zero, IntPtr.Zero);
            DestroyWindow(window); return 0;
        }

        public static void Measure(string text, string face)
        {
            foreach (string way in new[] { "set text", "typed" })
            {
                IntPtr window = Create();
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
Write-Result 'machine' "product=$($v.ProductName) $($v.DisplayVersion) | build=$($v.CurrentBuild).$($v.UBR) | architecture=$env:PROCESSOR_ARCHITECTURE | 64-bit process=$([Environment]::Is64BitProcess) | PowerShell=$($PSVersionTable.PSVersion) | user=$env:USERNAME | session=$([Diagnostics.Process]::GetCurrentProcess().SessionId)"
foreach ($file in 'dwrite.dll', 'usp10.dll', 'gdi32full.dll', 'msftedit.dll') {
  $i = (Get-Item "$env:windir\System32\$file").VersionInfo
  Write-Result 'machine' "file=$file | version=$($i.FileMajorPart).$($i.FileMinorPart).$($i.FileBuildPart).$($i.FilePrivatePart)"
}

Measure-System 'registry' {
  $link = Get-Item $LinkKey
  foreach ($n in 'Segoe UI', 'Tahoma', 'Microsoft Sans Serif', 'Calibri', 'Georgia') { Write-Result 'registry' "SystemLink[$n]=$(@($link.GetValue($n)) -join ' ; ')" }
  foreach ($file in "$env:windir\Fonts\RLISans-Regular.ttf", "$env:LOCALAPPDATA\Microsoft\Windows\Fonts\RLISans-Regular.ttf") {
    if (Test-Path $file) { Write-Result 'registry' "font file=$file | SHA-256=$((Get-FileHash $file -Algorithm SHA256).Hash.ToLower())" }
  }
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
foreach ($base in $bases + 'RLI Sans') {
  Measure-System 'GDI-coverage' { [FontChoice.Gdi]::Coverage($text, $base) }
  Measure-System 'GDI-metafile' { [FontChoice.Gdi]::Metafile($text, $base) }
  Measure-System 'GDI-pixels' { [FontChoice.Gdi]::Pixels($text, $base, [string[]]$covering) }
  Measure-System 'RichEdit' { [FontChoice.RichEdit]::Measure($text, $base) }
}

foreach ($font in @(@('RLI Sans', 'Segoe UI') + $covering | Select-Object -Unique)) {
  Measure-System 'font-scripts' { [FontChoice.Gdi]::ScriptsOf($font, [string[]]('rohg', 'DFLT', 'sogo', 'arab')) }
  Measure-System 'Uniscribe-shaping' { [FontChoice.Gdi]::Shape($text, $font) }
  if ($dw) { Measure-System 'DirectWrite-shaping' { $dw.Shape($text, $codes, $font, 'rhg') } }
}

# The pass line, by the drawn picture. The word has letters, vowels, the tone marks U+10D24-U+10D27 and the sakin U+10D22.
$wordCodes = 0x10D0C, 0x10D1F, 0x10D07, 0x10D25, 0x10D1D, 0x10D1A, 0x10D12, 0x10D19, 0x10D1D, 0x10D24, 0x10D01, 0x10D1E, 0x10D26, 0x10D00, 0x10D20, 0x10D27, 0x10D0A, 0x10D22
$word = -join ($wordCodes | ForEach-Object { [char]::ConvertFromUtf32($_) })
$english = 'Hello World 123, quick fox.'
$chess = -join [char[]](0x2654, 0x2656, 0x2658)
[FontChoice.Gdi]::DirectWriteForDrawing = $dw
Write-Result 'rendered' "the word is $(($wordCodes | ForEach-Object { 'U+' + $_.ToString('X') }) -join ' ')"
if ($dw) {
  foreach ($locale in 'en-us', 'rhg') { Measure-System 'DirectWrite-block' { $dw.Block(0x10D00, 0x10D3F, 'Segoe UI', $locale) } }
  foreach ($base in 'Segoe UI', 'RLI Sans') { Measure-System 'DirectWrite-TextLayout' { $dw.Layout($word, $base, 'rhg') } }
}
foreach ($base in 'Segoe UI', 'Calibri', 'Microsoft Sans Serif') {
  Measure-System 'rendered' { [FontChoice.Gdi]::Rendered('Rohingya word', $word, $base, 'RLI Sans') }
}
foreach ($base in 'Segoe UI', 'Calibri', 'Microsoft Sans Serif', 'Arial', 'Times New Roman') {
  Measure-System 'rendered' { [FontChoice.Gdi]::Rendered('English', $english, $base, $null) }
  if ($dw) { Measure-System 'English' { $dw.Layout($english, $base, 'en-us') } }
  Measure-System 'English' { [FontChoice.Gdi]::Metafile($english, $base) }
}
Measure-System 'check-link' { [FontChoice.Gdi]::Rendered('check of a new link, U+2654 U+2656 U+2658', $chess, 'Georgia', 'Segoe UI Symbol') }
if ($Phase -eq 'A') {
  foreach ($way in 'DirectWrite', 'Edit control', 'RichEdit') {
    foreach ($base in 'Segoe UI', 'RLI Sans') { Measure-System 'picture' { [FontChoice.Gdi]::Picture('Rohingya word', $way, $word, $base) } }
  }
  # Where the names of the fallback fonts are kept: read from the files of Windows, nothing is changed.
  foreach ($file in 'dwrite.dll', 'gdi32full.dll', 'gdi32.dll', 'usp10.dll', 'TextShaping.dll', 'msftedit.dll', 'win32kfull.sys', 'win32kbase.sys') {
    Measure-System 'names-in-files' {
      $bytes = [Text.Encoding]::GetEncoding(28591).GetString([IO.File]::ReadAllBytes("$env:windir\System32\$file"))
      $found = foreach ($name in 'Sans Serif Collection', 'Ebrima', 'Microsoft Sans Serif', 'Calibri', 'FontLink\SystemLink', 'SurrogateFallback', 'RLI Sans') {
        $wide = [Text.Encoding]::GetEncoding(28591).GetString([Text.Encoding]::Unicode.GetBytes($name))
        "$name=$($bytes.IndexOf($wide, [StringComparison]::Ordinal) -ge 0 -or $bytes.IndexOf($name, [StringComparison]::Ordinal) -ge 0)"
      }
      Write-Result 'names-in-files' "file=$file | $($found -join ' | ')"
    }
  }
  Measure-System 'language-packages' {
    $packages = @(Get-WindowsCapability -Online | Where-Object { $_.Name -like 'Language.Fonts*' })
    Write-Result 'language-packages' "font packages offered=$($packages.Count) | names=$(@($packages | ForEach-Object { $_.Name -replace '^Language.Fonts.|~.*$' } | Sort-Object -Unique) -join ', ')"
  }
}
Write-Result 'end' 'all systems were asked'
