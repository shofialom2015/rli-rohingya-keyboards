// DirectWrite test for Rohingya Phonetic Keyboard (run on Windows 10/11 after the installer has placed RLI Sans).
// For each base font and each sample text it lays the text out three ways and records what DirectWrite hands to
// the renderer in DrawGlyphRun (the font face and the glyph numbers, that is: what would be drawn):
//   automatic  the base font only; DirectWrite's own system fallback chooses a font for the Rohingya letters
//   custom     the same, with a fallback made by IDWriteFontFallbackBuilder that maps U+10D00-U+10D3F to RLI Sans
//              and hands everything else to the system fallback; set on the layout with SetFontFallback
//   explicit   RLI Sans named as the font of the whole text (the reference for joined letters and placed marks)
// A layout passes when its Rohingya letters are drawn from RLI Sans with exactly the glyphs of the explicit layout.
// The custom fallback belongs to one text layout, so only the program that owns the layout can set it.
// Arabic, Persian and Urdu samples check that the custom fallback leaves every other script as Windows draws it.
// Exit code 0 = the custom layouts all pass and the other scripts are unchanged. Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute.
#include <windows.h>
#include <dwrite_3.h>
#include <cmath>
#include <cstdio>
#include <string>
#include <vector>

struct Run { std::wstring family; UINT32 at, length; std::vector<UINT16> glyphs; std::vector<int> place; int level; bool rohingya; };

static bool is_rohingya_at(const WCHAR *s, UINT32 n) {
  return n >= 2 && s[0] == 0xD803 && s[1] >= 0xDD00 && s[1] <= 0xDD3F;
}
static std::wstring family_of(IDWriteFontFace *face) {
  std::wstring name = L"?";
  IDWriteFontFace3 *f3 = nullptr;
  if (FAILED(face->QueryInterface(__uuidof(IDWriteFontFace3), (void **)&f3))) return name;
  IDWriteLocalizedStrings *names = nullptr;
  if (SUCCEEDED(f3->GetFamilyNames(&names))) {
    UINT32 index = 0, length = 0; BOOL found = FALSE;
    names->FindLocaleName(L"en-us", &index, &found);
    if (!found) index = 0;
    if (SUCCEEDED(names->GetStringLength(index, &length))) {
      name.assign(length + 1, L'\0');
      names->GetString(index, &name[0], length + 1);
      name.resize(length);
    }
    names->Release();
  }
  f3->Release();
  return name;
}

class Recorder final : public IDWriteTextRenderer {
 public:
  std::vector<Run> runs;
  STDMETHODIMP QueryInterface(REFIID id, void **out) override {
    if (id == __uuidof(IUnknown) || id == __uuidof(IDWritePixelSnapping) || id == __uuidof(IDWriteTextRenderer)) { *out = this; return S_OK; }
    *out = nullptr; return E_NOINTERFACE;
  }
  STDMETHODIMP_(ULONG) AddRef() override { return 1; }
  STDMETHODIMP_(ULONG) Release() override { return 1; }
  STDMETHODIMP IsPixelSnappingDisabled(void *, BOOL *off) override { *off = FALSE; return S_OK; }
  STDMETHODIMP GetCurrentTransform(void *, DWRITE_MATRIX *m) override { *m = {1, 0, 0, 1, 0, 0}; return S_OK; }
  STDMETHODIMP GetPixelsPerDip(void *, FLOAT *p) override { *p = 1; return S_OK; }
  STDMETHODIMP DrawGlyphRun(void *, FLOAT, FLOAT, DWRITE_MEASURING_MODE, const DWRITE_GLYPH_RUN *run,
                            const DWRITE_GLYPH_RUN_DESCRIPTION *about, IUnknown *) override {
    Run r;
    r.family = family_of(run->fontFace);
    r.at = about->textPosition; r.length = about->stringLength; r.level = (int)run->bidiLevel;
    r.glyphs.assign(run->glyphIndices, run->glyphIndices + run->glyphCount);
    // Where each glyph stands: its advance and its two offsets, in 64ths of a unit, so that joined letters and
    // marks are compared by their place as well as by their number.
    for (UINT32 i = 0; i < run->glyphCount; i++) {
      r.place.push_back(run->glyphAdvances ? (int)lroundf(run->glyphAdvances[i] * 64) : 0);
      r.place.push_back(run->glyphOffsets ? (int)lroundf(run->glyphOffsets[i].advanceOffset * 64) : 0);
      r.place.push_back(run->glyphOffsets ? (int)lroundf(run->glyphOffsets[i].ascenderOffset * 64) : 0);
    }
    r.rohingya = is_rohingya_at(about->string, about->stringLength);
    runs.push_back(r);
    return S_OK;
  }
  STDMETHODIMP DrawUnderline(void *, FLOAT, FLOAT, const DWRITE_UNDERLINE *, IUnknown *) override { return S_OK; }
  STDMETHODIMP DrawStrikethrough(void *, FLOAT, FLOAT, const DWRITE_STRIKETHROUGH *, IUnknown *) override { return S_OK; }
  STDMETHODIMP DrawInlineObject(void *, FLOAT, FLOAT, IDWriteInlineObject *, BOOL, BOOL, IUnknown *) override { return S_OK; }
};

static std::wstring text_of(std::initializer_list<unsigned> points) {
  std::wstring s;
  for (unsigned c : points) {
    if (c < 0x10000) { s += (WCHAR)c; continue; }
    c -= 0x10000; s += (WCHAR)(0xD800 + (c >> 10)); s += (WCHAR)(0xDC00 + (c & 0x3FF));
  }
  return s;
}
static std::string narrow(const std::wstring &w) { std::string s; for (WCHAR c : w) s += c < 128 ? (char)c : '?'; return s; }

enum Mode { AUTOMATIC, CUSTOM, EXPLICIT };
static bool lay_out(IDWriteFactory2 *factory, const wchar_t *base, const std::wstring &text, Mode mode, std::vector<Run> &runs) {
  IDWriteTextFormat *format = nullptr;
  if (FAILED(factory->CreateTextFormat(mode == EXPLICIT ? L"RLI Sans" : base, nullptr, DWRITE_FONT_WEIGHT_NORMAL,
                                       DWRITE_FONT_STYLE_NORMAL, DWRITE_FONT_STRETCH_NORMAL, 24.0f, L"en-us", &format))) return false;
  IDWriteTextLayout *layout = nullptr;
  bool ok = SUCCEEDED(factory->CreateTextLayout(text.c_str(), (UINT32)text.size(), format, 2000.0f, 200.0f, &layout));
  if (ok && mode == CUSTOM) {
    IDWriteTextLayout2 *layout2 = nullptr; IDWriteFontFallbackBuilder *builder = nullptr;
    IDWriteFontFallback *system = nullptr, *ours = nullptr;
    const DWRITE_UNICODE_RANGE rohingya = {0x10D00, 0x10D3F};
    const WCHAR *families[] = {L"RLI Sans"};
    ok = SUCCEEDED(layout->QueryInterface(__uuidof(IDWriteTextLayout2), (void **)&layout2)) &&
         SUCCEEDED(factory->CreateFontFallbackBuilder(&builder)) &&
         SUCCEEDED(builder->AddMapping(&rohingya, 1, families, 1, nullptr, nullptr, nullptr, 1.0f)) &&
         SUCCEEDED(factory->GetSystemFontFallback(&system)) && SUCCEEDED(builder->AddMappings(system)) &&
         SUCCEEDED(builder->CreateFontFallback(&ours)) && SUCCEEDED(layout2->SetFontFallback(ours));
    if (ours) ours->Release();
    if (system) system->Release();
    if (builder) builder->Release();
    if (layout2) layout2->Release();
  }
  if (ok) { Recorder recorder; ok = SUCCEEDED(layout->Draw(nullptr, &recorder, 0, 0)); runs = recorder.runs; }
  if (layout) layout->Release();
  format->Release();
  return ok;
}
// The glyphs of the Rohingya letters in text order, and whether every one of them comes from RLI Sans.
static std::vector<UINT16> rohingya_glyphs(std::vector<Run> runs, bool &all_ours, std::wstring &families) {
  std::vector<UINT16> glyphs; all_ours = true; families.clear();
  for (size_t i = 0; i < runs.size(); i++) for (size_t j = i + 1; j < runs.size(); j++) if (runs[j].at < runs[i].at) std::swap(runs[i], runs[j]);
  for (const Run &r : runs) {
    if (!r.rohingya) continue;
    glyphs.insert(glyphs.end(), r.glyphs.begin(), r.glyphs.end());
    if (r.family != L"RLI Sans") all_ours = false;
    if (families.find(r.family) == std::wstring::npos) families += (families.empty() ? L"" : L", ") + r.family;
  }
  if (glyphs.empty()) all_ours = false;
  return glyphs;
}
static std::vector<int> rohingya_places(std::vector<Run> runs) {
  std::vector<int> places;
  for (size_t i = 0; i < runs.size(); i++) for (size_t j = i + 1; j < runs.size(); j++) if (runs[j].at < runs[i].at) std::swap(runs[i], runs[j]);
  for (const Run &r : runs) if (r.rohingya) places.insert(places.end(), r.place.begin(), r.place.end());
  return places;
}
static std::string glyph_text(const std::vector<UINT16> &g) {
  std::string s; char b[8];
  for (UINT16 v : g) { snprintf(b, sizeof b, "%s%04X", s.empty() ? "" : ",", v); s += b; }
  return s;
}

int main() {
  IDWriteFactory2 *factory = nullptr;
  if (FAILED(DWriteCreateFactory(DWRITE_FACTORY_TYPE_SHARED, __uuidof(IDWriteFactory2), (IUnknown **)&factory))) {
    printf("DWRITE | no DirectWrite factory of version 2\n"); return 2;
  }
  struct Sample { const char *name; std::wstring text; };
  const Sample samples[] = {
    {"letters-and-Sakin", text_of({0x10D00, 0x10D01, 0x10D22})},
    {"word-with-Harbai", text_of({0x10D0C, 0x10D1D, 0x10D0E, 0x10D1F, 0x10D26, 0x10D16, 0x10D1D, 0x10D15})},
    {"word-with-Tela", text_of({0x10D07, 0x10D1D, 0x10D24, 0x10D14, 0x10D1E, 0x10D10, 0x10D1D})},
    {"letter-with-two-marks", text_of({0x10D01, 0x10D27, 0x10D24, 0x10D1D})},
    {"inside-English", text_of({'a', 'b', 'c', ' ', 0x10D00, 0x10D01, 0x10D22, ' ', 'x', 'y', 'z'})},
  };
  // Other right-to-left scripts: the custom fallback must draw them exactly as the automatic layout does.
  const Sample others[] = {
    {"Arabic", text_of({0x0633, 0x0644, 0x0627, 0x0645})},
    {"Persian", text_of({0x06AF, 0x0641, 0x062A, 0x06AF, 0x0648})},
    {"Urdu", text_of({0x06C1, 0x06D2, 0x0679, 0x06BA})},
    {"English", text_of({'T', 'y', 'p', 'e'})},
  };
  const wchar_t *bases[] = {L"Segoe UI", L"Calibri", L"Arial", L"Times New Roman", L"Consolas"};
  int automatic_pass = 0, custom_pass = 0, total = 0, english_kept = 0, english_total = 0;
  for (const wchar_t *base : bases) for (const Sample &s : samples) {
    std::vector<Run> a, c, e;
    if (!lay_out(factory, base, s.text, AUTOMATIC, a) || !lay_out(factory, base, s.text, CUSTOM, c) || !lay_out(factory, base, s.text, EXPLICIT, e)) {
      printf("DWRITE | base=%s | text=%s | layout failed\n", narrow(base).c_str(), s.name); total++; continue;
    }
    bool a_ours, c_ours, e_ours; std::wstring a_fam, c_fam, e_fam;
    const std::vector<UINT16> ag = rohingya_glyphs(a, a_ours, a_fam), cg = rohingya_glyphs(c, c_ours, c_fam), eg = rohingya_glyphs(e, e_ours, e_fam);
    const std::vector<int> ap = rohingya_places(a), cp = rohingya_places(c), ep = rohingya_places(e);
    const bool a_ok = e_ours && a_ours && ag == eg && ap == ep, c_ok = e_ours && c_ours && cg == eg && cp == ep;
    printf("DWRITE | base=%s | text=%s | glyph places: automatic %s, custom %s (advance and offsets of %d glyphs)\n", narrow(base).c_str(), s.name,
           ap == ep ? "same as explicit" : "DIFFER", cp == ep ? "same as explicit" : "DIFFER", (int)(ep.size() / 3));
    total++; automatic_pass += a_ok; custom_pass += c_ok;
    printf("DWRITE | base=%s | text=%s | explicit font=%s glyphs=%s\n", narrow(base).c_str(), s.name, narrow(e_fam).c_str(), glyph_text(eg).c_str());
    printf("DWRITE | base=%s | text=%s | automatic font=%s glyphs=%s | %s\n", narrow(base).c_str(), s.name, narrow(a_fam).c_str(), glyph_text(ag).c_str(), a_ok ? "same as explicit" : "DIFFERS from explicit");
    printf("DWRITE | base=%s | text=%s | custom font=%s glyphs=%s | %s\n", narrow(base).c_str(), s.name, narrow(c_fam).c_str(), glyph_text(cg).c_str(), c_ok ? "same as explicit" : "DIFFERS from explicit");
    // English beside the Rohingya letters keeps the base font under the custom fallback.
    for (const Run &r : c) if (!r.rohingya && r.at == 0 && s.text[0] == 'a') {
      english_total++; english_kept += r.family == base;
      printf("DWRITE | base=%s | text=%s | custom: English drawn from %s\n", narrow(base).c_str(), s.name, narrow(r.family).c_str());
    }
  }
  int others_same = 0, others_total = 0;
  for (const wchar_t *base : bases) for (const Sample &s : others) {
    std::vector<Run> a, c;
    others_total++;
    if (!lay_out(factory, base, s.text, AUTOMATIC, a) || !lay_out(factory, base, s.text, CUSTOM, c)) continue;
    bool same = a.size() == c.size() && !a.empty();
    for (size_t i = 0; same && i < a.size(); i++) same = a[i].family == c[i].family && a[i].glyphs == c[i].glyphs && a[i].at == c[i].at;
    others_same += same;
    printf("DWRITE | base=%s | text=%s | automatic font=%s | custom font=%s | %s\n", narrow(base).c_str(), s.name,
           a.empty() ? "?" : narrow(a[0].family).c_str(), c.empty() ? "?" : narrow(c[0].family).c_str(), same ? "unchanged" : "CHANGED");
  }
  printf("DWRITE RESULT | automatic same as explicit %d of %d | custom fallback same as explicit %d of %d | English keeps its font %d of %d | other scripts unchanged %d of %d\n",
         automatic_pass, total, custom_pass, total, english_kept, english_total, others_same, others_total);
  factory->Release();
  // Every count is held against the number of observations the test is built to make, so a sample that was never
  // laid out cannot pass as "0 of 0".
  const int n_bases = (int)(sizeof bases / sizeof bases[0]);
  const int want_total = n_bases * (int)(sizeof samples / sizeof samples[0]), want_english = n_bases, want_others = n_bases * (int)(sizeof others / sizeof others[0]);
  const bool complete = total == want_total && english_total == want_english && others_total == want_others;
  printf("DWRITE COMPLETE | %s | Rohingya samples %d of %d | English observations %d of %d | other-script samples %d of %d\n", complete ? "yes" : "NO",
         total, want_total, english_total, want_english, others_total, want_others);
  return complete && custom_pass == total && english_kept == english_total && others_same == others_total ? 0 : 1;
}
