// How Windows chooses a font and a direction by itself, for Arabic, Urdu and Rohingya (run on Windows 10/11).
// DirectWrite lays each sample out in Segoe UI under several language tags and reports what it hands to the renderer:
// the font its own system fallback chose, the direction level of each run (even = left to right, odd = right to left)
// and how many glyphs came out. Nothing is changed on the machine. Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute.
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


int main() {
  IDWriteFactory2 *factory = nullptr;
  if (FAILED(DWriteCreateFactory(DWRITE_FACTORY_TYPE_SHARED, __uuidof(IDWriteFactory2), (IUnknown **)&factory))) { printf("ROUTE | no DirectWrite factory of version 2\n"); return 2; }
  struct Sample { const char *name; std::wstring text; };
  const Sample samples[] = {
    {"Arabic", text_of({0x0633, 0x0644, 0x0627, 0x0645})},
    {"Urdu", text_of({0x0679, 0x06BE, 0x06CC, 0x06A9})},
    {"Rohingya", text_of({0x10D11, 0x10D1E, 0x10D03, 0x10D1D, 0x10D01, 0x10D22})},
    {"English then Rohingya", text_of({'a', 'b', ' ', 0x10D11, 0x10D1E, 0x10D03})},
  };
  const wchar_t *bases[] = {L"Segoe UI", L"RLI Sans"};
  const wchar_t *tags[] = {L"en-us", L"ar", L"ur", L"rhg", L"rhg-Rohg", L"rhg-Zzzz", L""};
  for (const wchar_t *base : bases) for (const wchar_t *tag : tags) for (const Sample &s : samples) {
    IDWriteTextFormat *format = nullptr; IDWriteTextLayout *layout = nullptr;
    if (FAILED(factory->CreateTextFormat(base, nullptr, DWRITE_FONT_WEIGHT_NORMAL, DWRITE_FONT_STYLE_NORMAL, DWRITE_FONT_STRETCH_NORMAL, 24.0f, tag, &format))) {
      printf("ROUTE | base=%s | tag=%s | %s | no text format\n", narrow(base).c_str(), narrow(tag).c_str(), s.name); continue;
    }
    std::string out;
    if (SUCCEEDED(factory->CreateTextLayout(s.text.c_str(), (UINT32)s.text.size(), format, 2000.0f, 200.0f, &layout))) {
      Recorder recorder;
      if (SUCCEEDED(layout->Draw(nullptr, &recorder, 0, 0))) {
        for (const Run &r : recorder.runs) {
          char b[200];
          snprintf(b, sizeof b, "%s[text %u+%u font=%s level=%d glyphs=%u]", out.empty() ? "" : " ", r.at, r.length, narrow(r.family).c_str(), r.level, (unsigned)r.glyphs.size());
          out += b;
        }
      } else out = "draw failed";
      layout->Release();
    } else out = "layout failed";
    printf("ROUTE | base=%s | tag=%s | %s | %s\n", narrow(base).c_str(), narrow(tag).c_str(), s.name, out.c_str());
    format->Release();
  }
  factory->Release();
  return 0;
}
