// Rohingya Phonetic Keyboard for Windows: a Text Services Framework (TSF) keyboard.
// Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute.
// The typing rules come from the same Rust engine as the phone keyboard (rsk.h).
// Nothing typed is stored or sent; this DLL has no network code.
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <sddl.h>
#include <ole2.h>
#include <olectl.h>
#include <msctf.h>
#include <string>
#include <vector>
#include <new>
#include <richedit.h>
#include <oleacc.h>
#include <cwchar>
#include "rsk.h"
#include "fontcmap.h"
#include "wordtext.h"
#include "passwordbox.h"
#include <map>
#include <cmath>
#include <algorithm>
#include <functional>
using wordtext::is_rohingya_at; using wordtext::is_tone_mark_at; using wordtext::trailing_tone_marks;
using wordtext::stack_top; using wordtext::rohingya_only; using wordtext::xml_lacks_rtl_mark;
using wordtext::has_no_letters; using wordtext::xml_any_run_lacks_rtl; using wordtext::rtl_stretches;
using wordtext::xml_text_marks; using wordtext::xml_paragraph_marks; using wordtext::any_unmarked; using wordtext::xml_own_paragraph;

// Declarations missing from the MinGW headers (values from the Windows SDK msctf.h).
#ifndef TF_CLIENTID_NULL
#define TF_CLIENTID_NULL ((TfClientId)0)
#endif
static const IID IID_ITfTextInputProcessorEx_ = {0x6e4e2102, 0xf9cd, 0x433d, {0xb4, 0x96, 0x30, 0x3c, 0xe0, 0x3a, 0x65, 0x07}};
struct ITfTextInputProcessorEx_ : public ITfTextInputProcessor {
  virtual HRESULT STDMETHODCALLTYPE ActivateEx(ITfThreadMgr *ptim, TfClientId tid, DWORD dwFlags) = 0;
};
static const GUID TIPCAP_IMMERSIVESUPPORT = {0x13a016df, 0x560b, 0x46cd, {0x94, 0x7a, 0x4c, 0x3a, 0xf1, 0xe0, 0xe3, 0x5d}};
static const GUID TIPCAP_SYSTRAYSUPPORT = {0x25504fb4, 0x7bab, 0x4bc1, {0x9c, 0x69, 0xcf, 0x81, 0x89, 0x0f, 0x0e, 0xf5}};
// Programs may start the text framework so that it only loads keyboards in these two groups (ITfThreadMgrEx::ActivateEx
// with TF_TMAE_COMLESS or TF_TMAE_UIELEMENTENABLEDONLY); a keyboard outside them is skipped there and the US keys
// come through. This keyboard qualifies for both: it needs no COM while typing, and its only window is its own
// suggestion row. Other keyboards for Windows, such as Mozc, register both as well.
static const GUID TIPCAP_COMLESS = {0x364215d9, 0x75bc, 0x11d7, {0xa6, 0xef, 0x00, 0x06, 0x5b, 0x84, 0x43, 0x5c}};
static const GUID TIPCAP_UIELEMENTENABLED = {0x49d2f9cf, 0x1f5e, 0x11d7, {0xa6, 0xd3, 0x00, 0x06, 0x5b, 0x84, 0x43, 0x5c}};

// {B9D4760F-4C07-44E5-86C5-54B783A942D2}
static const CLSID CLSID_RLI = {0xb9d4760f, 0x4c07, 0x44e5, {0x86, 0xc5, 0x54, 0xb7, 0x83, 0xa9, 0x42, 0xd2}};
// {0BF6E755-2B23-405A-9AD0-885B6636A4AB}
static const GUID GUID_PROFILE = {0x0bf6e755, 0x2b23, 0x405a, {0x9a, 0xd0, 0x88, 0x5b, 0x66, 0x36, 0xa4, 0xab}};
static const wchar_t NAME[] = L"Rohingya Phonetic Keyboard";   // the product: the name of the registered class
// The keyboard list (Windows key + Space, Settings) shows the language on the first line and this on the second. The
// list already says it is a list of keyboards, so the entry reads "Rohingya" / "Rohingya Phonetic".
static const wchar_t LIST_NAME[] = L"Rohingya Phonetic";
static const wchar_t CONFIG_KEY[] = L"Software\\Rohingya Language Institute\\RLI Rohingya Phonetic";

static HINSTANCE g_inst;
static LONG g_refs;
static void trace(const char *what, long a, long b, long c);   // recording for fault finding, off unless asked for
static bool is_word_document(HWND h);
static HWND powerpoint_pane(HWND h);                            // PowerPoint's document window holding h, else null
// How a letter reaches a Word document. Text that a keyboard writes into Word through the text framework is stored
// as right-to-left text in Office's default right-to-left language, and Word gives it that language's font: with a
// right-to-left language among the Office languages every letter after the first lost the Rohingya font, whichever
// way it was written (plain, in a composition, inserted at the selection, with or without its language stated). The
// same letters arriving as typed characters keep the keyboard's language and the cursor's font (all measured 30 Dec
// 2026). So in a Word document the letter is handed to Word's window as characters. They are queued ahead of the
// next key the program fetches, so the order of typing is kept. While the recording is on, a file "word-plain" beside it writes the old
// way instead, for comparison.
static bool trace_on();
static std::wstring trace_file();
static bool word_writes_plain() {
#ifdef RLI_RECORDER
  if (!trace_on()) return false;
  static thread_local DWORD read_at = 0; static thread_local bool plain = false;
  const DWORD now = GetTickCount();
  if (read_at && now - read_at < 1000) return plain;
  read_at = now | 1;
  std::wstring file = trace_file();
  const size_t cut = file.find_last_of(L'\\');
  plain = cut != std::wstring::npos && GetFileAttributesW((file.substr(0, cut + 1) + L"word-plain").c_str()) != INVALID_FILE_ATTRIBUTES;
  return plain;
#else
  return false;
#endif
}
static thread_local bool t_line_end_handed = false;   // the Sakin before Enter or Tab is on its way to Word or LibreOffice as typing
static thread_local bool t_line_end_asking = false;   // the program is asking about Enter or Tab right now
static bool is_classic_edit(HWND h);
static std::string rich_before(HWND h);
static void typed_watch();                                    // see Suggestions::typed
static std::string edit_before(HWND h);                        // the text before the cursor of a classic Windows text box
// The text before the cursor in its paragraph, as Word's own objects give it. In a text box, a header or a note Word
// gives the keyboard no text before the cursor the usual way (measured 1 Jan 2027: nothing read at 6 of 6 keys in a
// text box), and the word being typed would not be known. Read when a key goes down, used by that key only.
static struct { HWND window = nullptr; DWORD at = 0; std::wstring text; } g_word_before;
static bool edit_replace(HWND h, size_t gone, const std::wstring &ins);
static bool edit_fits(HWND h, size_t more);
static bool edit_leaves_one(HWND h, size_t more);
static bool trace_on();
static DWORD g_last_key = 0;            // tick of the last key this keyboard saw, or of its last own change

static std::string to_utf8(const std::wstring &w) {
  if (w.empty()) return {};
  int n = WideCharToMultiByte(CP_UTF8, 0, w.data(), (int)w.size(), nullptr, 0, nullptr, nullptr);
  std::string s(n, '\0');
  WideCharToMultiByte(CP_UTF8, 0, w.data(), (int)w.size(), &s[0], n, nullptr, nullptr);
  return s;
}
static std::wstring to_wide(const char *s) {
  if (!s || !*s) return {};
  int n = MultiByteToWideChar(CP_UTF8, 0, s, -1, nullptr, 0);
  std::wstring w(n, L'\0');
  MultiByteToWideChar(CP_UTF8, 0, s, -1, &w[0], n);
  w.resize(n - 1);
  return w;
}
static bool down(int vk) { return (GetKeyState(vk) & 0x8000) != 0; }

// What a key does, decided before it is eaten. 0 pass, 1 swallow, 2 type, 3 end of line (pass, add Sakin first).
static int classify(WPARAM vk, uint32_t *mods) {
  bool altgr = down(VK_RMENU);
  bool ctrl = down(VK_CONTROL), alt = down(VK_MENU);
  if (down(VK_LWIN) || down(VK_RWIN)) return 0;
  if (!altgr && (ctrl || alt)) return 0;           // shortcuts (Ctrl+C, Alt+Tab ...) go to the application
  if (vk == VK_RETURN || vk == VK_TAB) return 3;
  *mods = (down(VK_SHIFT) ? 1u : 0u) | (altgr ? 2u : 0u);
  RskResult r = rsk_press("", 0, (uint32_t)vk, *mods, 0);  // the action does not depend on the text
  rsk_free(r.insert);
  return r.action;
}

// ---- Word suggestions: the same list and rules as the phone keyboard ----
// A small row under the cursor while a word is typed. Click a word, or press Up arrow to step into the
// row, Left/Right to move, Enter or Space to choose, Esc to close. Without Up arrow every key types as usual.
class TextService;
static void svc_pick(TextService *t, int i);
static void svc_hold(TextService *t);
static void svc_let_go(TextService *t);
static bool svc_may_show(TextService *t, ITfContext *ctx, TfEditCookie ec, LONG moves_then);   // is the row still for the text in use?
static const wchar_t SUG_CLASS[] = L"RLIRohingyaPhoneticSuggestions";
struct Suggestions {
  std::vector<std::string> raw;      // UTF-8, as the engine gave them
  std::vector<std::wstring> shown;
  std::vector<RECT> cells;
  int sel = -1;
  HWND wnd = nullptr;
  HWND over = nullptr;                // the window being typed in when the row was shown
  ITfContext *in = nullptr;           // the text it was made for: compared only, never called
  HFONT font = nullptr;
  int dpi = 96;                       // screen scale, so the row is the same size on high-resolution screens
  bool off = false;                   // the keyboard is switched off: nothing is shown
  std::string made_for;               // the text before the cursor the row was made for
  // An Excel cell gives no text before the cursor, and neither does LibreOffice (Writer, Calc, Impress). What the
  // keyboard itself has typed there is remembered instead, until a key or a click may have moved the cursor.
  std::wstring typed;
  HWND typed_in = nullptr;
  bool visible() const { return !raw.empty(); }
};
static void sug_hide(Suggestions &s);
static LRESULT CALLBACK sug_proc(HWND h, UINT m, WPARAM w, LPARAM l) {
  Suggestions *s = (Suggestions *)GetWindowLongPtrW(h, 0);
  switch (m) {
    case WM_TIMER:      // typing has moved to another window (Excel closing a cell, a click elsewhere): the row goes
      if (s && s->visible() && GetFocus() != s->over) sug_hide(*s);
      return 0;
    case WM_MOUSEACTIVATE: return MA_NOACTIVATE;      // never take the focus from the app being typed in
    case WM_LBUTTONDOWN:
      if (s) {
        POINT p = {(short)LOWORD(l), (short)HIWORD(l)};
        for (size_t i = 0; i < s->cells.size(); i++)
          if (PtInRect(&s->cells[i], p)) { svc_pick((TextService *)GetWindowLongPtrW(h, sizeof(LONG_PTR)), (int)i); break; }
      }
      return 0;
    case WM_PAINT: {
      PAINTSTRUCT ps; HDC dc = BeginPaint(h, &ps);
      RECT rc; GetClientRect(h, &rc);
      HBRUSH bg = CreateSolidBrush(RGB(255, 255, 255)); FillRect(dc, &rc, bg); DeleteObject(bg);
      HBRUSH edge = CreateSolidBrush(RGB(0xC8, 0xD6, 0xCB)); FrameRect(dc, &rc, edge); DeleteObject(edge);
      if (s) {
        HGDIOBJ old = SelectObject(dc, s->font); SetBkMode(dc, TRANSPARENT);
        for (size_t i = 0; i < s->cells.size(); i++) {
          RECT c = s->cells[i];
          if ((int)i == s->sel) { HBRUSH hb = CreateSolidBrush(RGB(0xE3, 0xF1, 0xE6)); FillRect(dc, &c, hb); DeleteObject(hb); }
          if (i) { RECT line = {c.left, c.top + 8, c.left + 1, c.bottom - 8}; HBRUSH lb = CreateSolidBrush(RGB(0xDF, 0xEA, 0xDF)); FillRect(dc, &line, lb); DeleteObject(lb); }
          SetTextColor(dc, (int)i == s->sel ? RGB(0x0B, 0x66, 0x23) : RGB(0x0C, 0x24, 0x16));
          DrawTextW(dc, s->shown[i].c_str(), (int)s->shown[i].size(), &c, DT_CENTER | DT_VCENTER | DT_SINGLELINE | DT_RTLREADING | DT_NOPREFIX);
        }
        SelectObject(dc, old);
      }
      EndPaint(h, &ps); return 0;
    }
  }
  return DefWindowProcW(h, m, w, l);
}
static void sug_hide(Suggestions &s) {
  s.raw.clear(); s.shown.clear(); s.cells.clear(); s.sel = -1;
  if (s.wnd) { KillTimer(s.wnd, 1); ShowWindow(s.wnd, SW_HIDE); }
}
static void sug_draw(Suggestions &s, TextService *owner, const RECT *caret) {
  if (!s.visible()) { sug_hide(s); return; }
  if (!s.wnd) {
    WNDCLASSEXW wc = {}; wc.cbSize = sizeof wc;
    wc.lpfnWndProc = sug_proc; wc.hInstance = g_inst; wc.lpszClassName = SUG_CLASS; wc.cbWndExtra = 2 * sizeof(LONG_PTR);
    wc.hCursor = LoadCursor(nullptr, IDC_HAND);
    RegisterClassExW(&wc);   // fails harmlessly when already registered in this process
    s.wnd = CreateWindowExW(WS_EX_TOOLWINDOW | WS_EX_TOPMOST | WS_EX_NOACTIVATE, SUG_CLASS, L"", WS_POPUP,
                            0, 0, 10, 10, nullptr, nullptr, g_inst, nullptr);
    if (!s.wnd) { s.raw.clear(); s.shown.clear(); s.cells.clear(); return; }
    SetWindowLongPtrW(s.wnd, 0, (LONG_PTR)&s);
    SetWindowLongPtrW(s.wnd, sizeof(LONG_PTR), (LONG_PTR)owner);
    HDC sc = GetDC(nullptr); s.dpi = GetDeviceCaps(sc, LOGPIXELSY); ReleaseDC(nullptr, sc);
    if (s.dpi < 96) s.dpi = 96;
    s.font = CreateFontW(-MulDiv(22, s.dpi, 96), 0, 0, 0, FW_NORMAL, 0, 0, 0, DEFAULT_CHARSET, 0, 0, CLEARTYPE_QUALITY, 0, L"RLI Sans");
  }
  HDC dc = GetDC(s.wnd); HGDIOBJ old = SelectObject(dc, s.font);
  int x = 1, h = MulDiv(40, s.dpi, 96);
  s.cells.clear();
  for (auto &w : s.shown) {
    RECT r = {0, 0, 0, 0};
    DrawTextW(dc, w.c_str(), (int)w.size(), &r, DT_CALCRECT | DT_SINGLELINE | DT_RTLREADING | DT_NOPREFIX);
    int cw = (r.right - r.left) + MulDiv(28, s.dpi, 96), mn = MulDiv(64, s.dpi, 96); if (cw < mn) cw = mn;
    s.cells.push_back({x, 1, x + cw, h - 1}); x += cw;
  }
  SelectObject(dc, old); ReleaseDC(s.wnd, dc);
  if (caret) {
    // The row starts at the cursor and runs to the right, unless that would take it past the right edge of the
    // window in front and there is room to the left: then it runs to the left from the cursor, as after a Rohingya
    // word at the right margin of a right-to-left line (run 32, 2 Jan 2027: the row ran past Word's window edge; run
    // 33: always running left took it past the left edge after English). From 98e7496's idea; that repair's font
    // changes are left out, since run 32 measured the chosen word's fonts right 3 of 3.
    int W = x + 1, X = caret->left, Y = caret->bottom + 4;
    RECT front = {};
    HWND fg = GetForegroundWindow();
    if (fg && GetWindowRect(fg, &front) && X + W > front.right && caret->left - W >= front.left) X = caret->left - W;
    MONITORINFO mi = {}; mi.cbSize = sizeof mi;
    POINT pt = {caret->left, caret->bottom};
    if (GetMonitorInfoW(MonitorFromPoint(pt, MONITOR_DEFAULTTONEAREST), &mi)) {
      if (X + W > mi.rcWork.right) X = mi.rcWork.right - W;
      if (X < mi.rcWork.left) X = mi.rcWork.left;
      if (Y + h > mi.rcWork.bottom) Y = caret->top - h - 4;   // no room below: show it above the line
    }
    SetWindowPos(s.wnd, HWND_TOPMOST, X, Y, W, h, SWP_NOACTIVATE | SWP_SHOWWINDOW);
    s.over = GetFocus();
    SetTimer(s.wnd, 1, 250, nullptr);
  }
  InvalidateRect(s.wnd, nullptr, TRUE);
}
// Setting: HKCU\Software\Rohingya Language Institute\RLI Rohingya Phonetic, Suggestions (DWORD), 0 = off. Default on.
static bool suggestions_on() {
  DWORD v = 1, sz = sizeof v;
  if (RegGetValueW(HKEY_CURRENT_USER, L"Software\\Rohingya Language Institute\\RLI Rohingya Phonetic", L"Suggestions",
                   RRF_RT_REG_DWORD, nullptr, &v, &sz) != ERROR_SUCCESS) return true;
  return v != 0;
}
static void sug_set(Suggestions &s, const std::string &before) {
  s.raw.clear(); s.shown.clear(); s.sel = -1;
  s.made_for = before;
  if (s.off || !suggestions_on()) return;
  char *list = rsk_suggest(before.c_str(), 3, 0);
  if (!list) return;
  std::string all(list); rsk_free(list);
  size_t a = 0;
  while (a <= all.size()) {
    size_t b = all.find('\x01', a); if (b == std::string::npos) b = all.size();
    if (b > a) { s.raw.push_back(all.substr(a, b - a)); s.shown.push_back(to_wide(s.raw.back().c_str())); }
    a = b + 1;
  }
}

// ---- Edit session: reads the text before the cursor and applies the engine's answer ----
enum Mode { KEY, END_OF_LINE, PICK, REFRESH };
// Keys whose edit session the program has put off until later (all on the program's one input thread). While any is
// waiting, later keys wait behind it, so letters are never typed out of order.
static int g_keys_waiting = 0;
static LONG g_text_moves = 0;       // how often the focus or the cursor went to another text (see passwordbox.h)
static void word_after_key(HWND h, bool marks, size_t sign_len, bool word_end);
static void word_hide_sign_ask(HWND h);
static void word_finish_typed(HWND h);
static void trace_undo(HWND h, long point);
static void trace_excel_cell(long point);
// ---- The search boxes of Windows: the first letter of an empty box ----
// The search box of the Start menu and the search field of Settings lay Rohingya letters out from left to right
// until the box has once held a right-to-left character it knows; from then on they lay Rohingya out from the right
// and joined, typed or pasted (measured 1 Jan 2027, Windows Server 2025 and Windows 11: Arabic, Hebrew, N'Ko and
// Adlam switch the box, a Rohingya letter does not; a composition, a stated language and Ctrl+right Shift change
// nothing). So before the first letter of an empty box there, a right-to-left mark is put in and taken out again in
// the same step. Nothing of it stays: the stored text holds the letters alone. Allowed by Shofi Alom on 1 Jan 2027
// for these two boxes only; everywhere else the keyboard writes no direction character.
static bool in_windows_search() {
  static int known = -1;
  if (known < 0) {
    WCHAR path[MAX_PATH] = {};
    const DWORD n = GetModuleFileNameW(nullptr, path, MAX_PATH);
    const WCHAR *name = path;
    for (DWORD i = 0; i < n && i < MAX_PATH; i++) if (path[i] == L'\\') name = path + i + 1;
    known = n && n < MAX_PATH && (!_wcsicmp(name, L"SearchHost.exe") || !_wcsicmp(name, L"SystemSettings.exe"));
  }
  return known == 1;
}
static bool starts_rohingya(const std::wstring &t) {
  return t.size() >= 2 && t[0] == 0xD803 && t[1] >= 0xDD00 && t[1] <= 0xDD3F;
}
// No character stands before or after the place the text goes to. A formatted box of Windows' newer programs
// (RichEditBox, the Start menu's search box) always ends with a paragraph mark that nobody typed: a box holding only
// that mark counts as empty (run 28, 1 Jan 2027: the first-letter step never ran in the Start search box, 0 of 20,
// while it ran in the Settings field, a plain box, 20 of 20).
static bool box_is_empty(TfEditCookie ec, ITfRange *at) {
  ITfRange *look = nullptr;
  if (FAILED(at->Clone(&look)) || !look) return false;
  LONG before = 0, after = 0;
  const bool read = SUCCEEDED(look->ShiftStart(ec, -1, &before, nullptr)) && SUCCEEDED(look->ShiftEnd(ec, 2, &after, nullptr));
  bool empty = read && before == 0 && after == 0;
  if (read && before == 0 && after == 1) {
    WCHAR c = 0; ULONG got = 0;
    empty = SUCCEEDED(look->GetText(ec, 0, &c, 1, &got)) && got == 1 && (c == L'\r' || c == L'\n');
  }
  look->Release();
  if (!empty && in_windows_search()) trace("first-skip", read, before, after);   // recording: why the step did not run
  return empty;
}
static HRESULT put_first_letter(TfEditCookie ec, ITfRange *target, const std::wstring &ins) {
  const HRESULT in = target->SetText(ec, 0, L"\x200F", 1);
  const HRESULT out = target->SetText(ec, 0, L"", 0);
  trace("first", in, out, 0);
  return target->SetText(ec, 0, ins.c_str(), (LONG)ins.size());   // written over whatever the range still holds
}
#ifdef RLI_RECORDER
// Measuring only, never in a release build: other ways of handing text to a program, to learn whether a box of
// Windows lays the letters out differently for them. The way is named by one digit in a file "route-trial" beside
// the record: 1 inside a composition, 2 inside a composition with the language stated, 3 plain with the language
// stated, 4 plain with Arabic stated as the language (to learn whether the box reads the statement at all),
// 5 and 6 only for the first letter of an empty box: a right-to-left mark put in and taken out again before the
// letter (5), or put in together with the letter and then taken out (6). Nothing of it stays in the text.
static LANGID route_language();
static int route_trial() {
  WCHAR dir[MAX_PATH] = {};
  const DWORD n = GetEnvironmentVariableW(L"LOCALAPPDATA", dir, MAX_PATH);
  if (!n || n >= MAX_PATH) return 0;
  const std::wstring name = std::wstring(dir) + L"\\RLI Rohingya Phonetic\\route-trial";
  HANDLE f = CreateFileW(name.c_str(), GENERIC_READ, FILE_SHARE_READ | FILE_SHARE_WRITE, nullptr, OPEN_EXISTING, 0, nullptr);
  if (f == INVALID_HANDLE_VALUE) return 0;
  char c = 0; DWORD got = 0;
  ReadFile(f, &c, 1, &got, nullptr);
  CloseHandle(f);
  return got == 1 && c >= '1' && c <= '6' ? c - '0' : 0;
}
struct RouteSink : ITfCompositionSink {
  STDMETHODIMP QueryInterface(REFIID riid, void **pp) override {
    if (riid == IID_IUnknown || riid == IID_ITfCompositionSink) { *pp = this; return S_OK; }
    *pp = nullptr; return E_NOINTERFACE;
  }
  STDMETHODIMP_(ULONG) AddRef() override { return 2; }
  STDMETHODIMP_(ULONG) Release() override { return 1; }
  STDMETHODIMP OnCompositionTerminated(TfEditCookie, ITfComposition *) override { return S_OK; }
};
static HRESULT route_put(ITfContext *ctx, TfEditCookie ec, ITfRange *target, const std::wstring &ins, int route, bool first) {
  static const GUID language_property = {0x3280ce20, 0x8032, 0x11d2, {0xb6, 0x03, 0x00, 0x10, 0x5a, 0x27, 0x99, 0xb5}};   // GUID_PROP_LANGID
  static RouteSink sink;
  ITfComposition *composition = nullptr;
  if (route == 1 || route == 2) {
    ITfContextComposition *cc = nullptr;
    HRESULT started = ctx->QueryInterface(IID_ITfContextComposition, (void **)&cc);
    if (SUCCEEDED(started)) { started = cc->StartComposition(ec, target, &sink, &composition); cc->Release(); }
    trace("route-c", route, started, composition != nullptr);
  }
  if (route == 5 || route == 6) {
    if (!first) return target->SetText(ec, 0, ins.c_str(), (LONG)ins.size());
    HRESULT in = E_FAIL, out = E_FAIL;
    if (route == 5) {
      in = target->SetText(ec, 0, L"\x200F", 1);
      out = target->SetText(ec, 0, L"", 0);
      const HRESULT put5 = target->SetText(ec, 0, ins.c_str(), (LONG)ins.size());
      trace("route-m", route, in, out);
      return put5;
    }
    const std::wstring both = L"\x200F" + ins;
    in = target->SetText(ec, 0, both.c_str(), (LONG)both.size());
    ITfRange *mark = nullptr;
    if (SUCCEEDED(in) && SUCCEEDED(target->Clone(&mark))) {
      LONG moved = 0;
      mark->Collapse(ec, TF_ANCHOR_START);
      mark->ShiftEnd(ec, 1, &moved, nullptr);
      out = moved == 1 ? mark->SetText(ec, 0, L"", 0) : E_FAIL;
      mark->Release();
    }
    trace("route-m", route, in, out);
    return in;
  }
  const HRESULT put = target->SetText(ec, 0, ins.c_str(), (LONG)ins.size());
  if (route >= 2) {
    const LANGID language = route == 4 ? (LANGID)0x0401 : route_language();
    ITfProperty *property = nullptr;
    HRESULT stated = ctx->GetProperty(language_property, &property);
    if (SUCCEEDED(stated) && property) {
      VARIANT v; VariantInit(&v); v.vt = VT_I4; v.lVal = language;
      stated = property->SetValue(ec, target, &v);
      property->Release();
    }
    trace("route-l", route, stated, language);
  }
  if (composition) { composition->EndComposition(ec); composition->Release(); }
  return put;
}
#endif
class EditSession final : public ITfEditSession {
  LONG refs = 1;
  ITfContext *ctx;
  WPARAM vk; uint32_t mods; Mode mode; std::string choice;
  Suggestions *sug; TextService *owner;
  const LONG moves_then = g_text_moves;   // when the program runs this late, the focus may be elsewhere
public:
  bool reached = false;     // the cursor was read: from here on the session acts, so it is never asked for again
  bool waiting = false;     // put off by the program, counted in g_keys_waiting
  EditSession(ITfContext *c, WPARAM v, uint32_t m, Mode md, Suggestions *s, TextService *o, std::string ch = {})
    : ctx(c), vk(v), mods(m), mode(md), choice(std::move(ch)), sug(s), owner(o) {
    // Windows may run the session later, after the keyboard was switched off: it keeps the text service (and with it
    // the suggestion row) and the DLL in memory until it is done.
    ctx->AddRef(); svc_hold(owner); InterlockedIncrement(&g_refs);
  }
  ~EditSession() {
    if (waiting && g_keys_waiting > 0) g_keys_waiting--;   // dropped by the program without running
    ctx->Release(); svc_let_go(owner); InterlockedDecrement(&g_refs);
  }
  STDMETHODIMP QueryInterface(REFIID riid, void **pp) override {
    if (riid == IID_IUnknown || riid == IID_ITfEditSession) { *pp = this; AddRef(); return S_OK; }
    *pp = nullptr; return E_NOINTERFACE;
  }
  STDMETHODIMP_(ULONG) AddRef() override { return InterlockedIncrement(&refs); }
  STDMETHODIMP_(ULONG) Release() override { LONG n = InterlockedDecrement(&refs); if (!n) delete this; return n; }

  // The same text read the other way: from the start of the document up to the cursor, keeping the end of it.
  // For programs that do not let the start of a range be moved back.
  std::string from_start(TfEditCookie ec, ITfRange *range) {
    std::wstring before;
    ITfRange *all = nullptr;
    if (SUCCEEDED(ctx->GetStart(ec, &all)) && all) {
      bool whole = false;
      if (SUCCEEDED(all->ShiftEndToRange(ec, range, TF_ANCHOR_START)))
        for (int part = 0; part < 64; part++) {
          WCHAR buf[144]; ULONG n = 0;
          if (FAILED(all->GetText(ec, TF_TF_MOVESTART, buf, 143, &n))) break;
          if (n == 0) { whole = true; break; }
          before.append(buf, n);
          if (before.size() > 256) before.erase(0, before.size() - 128);
        }
      all->Release();
      if (!whole) before.clear();        // a very long text: the end of it was not reached
      if (before.size() > 128) before.erase(0, before.size() - 128);
    }
    trace("read2", (long)before.size(), 0, 0);
    return to_utf8(before);
  }
  static bool is_excel_window(HWND h) {
    WCHAR c[16] = {};
    return h && GetClassNameW(h, c, 15) && wcsncmp(c, L"EXCEL", 5) == 0;
  }
  // LibreOffice draws its own windows and hands no text to a keyboard (measured 1 Jan 2027, LibreOffice 26.8.4:
  // nothing read before the cursor at every key in Writer, Calc and Impress).
  static bool is_libreoffice_window(HWND h) {
    WCHAR c[24] = {};
    return h && GetClassNameW(h, c, 23) &&
           (wcscmp(c, L"SALFRAME") == 0 || wcscmp(c, L"SALSUBFRAME") == 0 || wcscmp(c, L"SALTMPSUBFRAME") == 0);
  }
  // The end of a text, enough to tell one place from another (whole when short).
  static std::string tail(const std::string &t) { return t.size() > 24 ? t.substr(t.size() - 24) : t; }
  // Text before the cursor (up to 128 UTF-16 units: a word of 60 letters and marks is still seen whole).
  static std::string before_of(TfEditCookie ec, ITfRange *range) {
    std::wstring before;
    ITfRange *back = nullptr;
    if (SUCCEEDED(range->Clone(&back))) {
      LONG moved = 0;
      back->Collapse(ec, TF_ANCHOR_START);
      back->ShiftStart(ec, -128, &moved, nullptr);
      // Some programs (an Excel cell) refuse a step past the start of their text instead of stopping there:
      // then the start is walked back one unit at a time.
      if (moved == 0) for (LONG one = -1, steps = 0; steps < 128 && one != 0; steps++) { one = 0; back->ShiftStart(ec, -1, &one, nullptr); moved += one; }
      WCHAR buf[144]; ULONG n = 0;
      if (SUCCEEDED(back->GetText(ec, 0, buf, 143, &n))) before.assign(buf, n);
      trace("read", moved, (long)n, 0);
      back->Release();
    }
    return to_utf8(before);
  }
  // Shows the suggestions for `before` under the range's position on screen.
  void show(TfEditCookie ec, ITfRange *at, const std::string &before) {
    if (!sug) return;
    if (!svc_may_show(owner, ctx, ec, moves_then)) { sug_hide(*sug); return; }
    sug->in = ctx;
    sug_set(*sug, before);
    RECT rc = {0, 0, 0, 0}; BOOL clipped = FALSE; bool have = false;
    ITfContextView *view = nullptr;
    if (sug->visible() && SUCCEEDED(ctx->GetActiveView(&view))) {
      have = SUCCEEDED(view->GetTextExt(ec, at, &rc, &clipped));
      view->Release();
    }
    if (!have) { sug_hide(*sug); return; }   // the app gives no cursor position: no row
    sug_draw(*sug, owner, &rc);
  }

  STDMETHODIMP DoEditSession(TfEditCookie ec) override {
    if (waiting) { waiting = false; if (g_keys_waiting > 0) g_keys_waiting--; }
    TF_SELECTION sel; ULONG got = 0;
    if (FAILED(ctx->GetSelection(ec, TF_DEFAULT_SELECTION, 1, &sel, &got)) || got != 1) return E_FAIL;
    reached = true;
    ITfRange *range = sel.range;
    std::string b8 = before_of(ec, range);
    if (b8.empty()) b8 = from_start(ec, range);
    const HWND where = GetFocus();
    bool asked = b8.empty() && !(b8 = edit_before(where)).empty();   // read from the box itself
    if (b8.empty() && !(b8 = rich_before(where)).empty()) asked = true;
    if (b8.empty() && g_word_before.window == where && GetTickCount() - g_word_before.at < 2000 && !g_word_before.text.empty()) {
      b8 = to_utf8(g_word_before.text); asked = true;                      // read from Word itself when the key went down
      trace("read4", (long)g_word_before.text.size(), 0, 0);
    }
    const bool unread = b8.empty() && (is_excel_window(where) || is_libreoffice_window(where));
    if (unread && sug && sug->typed_in == where) b8 = to_utf8(sug->typed);
    if (mode == REFRESH) { show(ec, range, b8); range->Release(); return S_OK; }
    // A word is only put in where the row was made: after a click elsewhere the text before the cursor is another.
    if (mode == PICK && sug && !b8.empty() && tail(b8) != tail(sug->made_for)) { sug_hide(*sug); range->Release(); return S_OK; }
    // In a classic text box nothing read means the start of the text, or text selected: the row is not for there.
    if (mode == PICK && sug && b8.empty() && is_classic_edit(where)) { sug_hide(*sug); range->Release(); return S_OK; }
    RskResult r = mode == END_OF_LINE ? rsk_end_of_line(b8.c_str(), 0)
                : mode == PICK ? rsk_pick(b8.empty() && sug ? sug->made_for.c_str() : b8.c_str(), choice.c_str())
                : rsk_press(b8.c_str(), 0, (uint32_t)vk, mods, 0);
    if (trace_on()) trace("text", mode, (long)to_wide(b8.c_str()).size(), r.action);
    if (r.action == 2) {
      std::wstring ins = to_wide(r.insert);
      ITfRange *target = nullptr;
      size_t gone = r.delete_utf16;       // how much of the old text the new text replaces
      if (SUCCEEDED(range->Clone(&target))) {
        LONG moved = 0;
        if (gone && !asked) target->ShiftStart(ec, -(LONG)gone, &moved, nullptr);
        if (gone && (asked || moved != -(LONG)gone)) {      // a box that gave no text back is not trusted to replace any
          // The program does not let old text be replaced (an Excel cell). When the new text begins with the old,
          // the rest of it is typed after it; else the key is typed as at the start of a text, and a pick is left.
          target->Release(); target = nullptr;
          const std::wstring all = to_wide(b8.c_str());
          const std::wstring old = all.size() >= gone ? all.substr(all.size() - gone) : std::wstring();
          if (!old.empty() && ins.compare(0, old.size(), old) == 0) ins.erase(0, old.size());
          else if (mode == KEY) {
            rsk_free(r.insert);
            r = rsk_press("", 0, (uint32_t)vk, mods, 0);
            ins = r.action == 2 ? to_wide(r.insert) : std::wstring();
          } else ins.clear();
          gone = 0;
          if (ins.empty() || FAILED(range->Clone(&target))) target = nullptr;
        }
      }
      // A classic text box that is nearly full cuts what does not fit, and a Rohingya letter is two units: half a
      // letter or a sign without its space was left (measured 29 Dec 2026). What does not fit whole is not written.
      // When a sign and the key's own character do not both fit, the key alone is typed if that fits.
      if (target && is_classic_edit(where) && (!edit_fits(where, ins.size()) || edit_leaves_one(where, ins.size()))) {
        trace("full", (long)ins.size(), 0, 0);
        bool plain = edit_fits(where, ins.size());           // fits, but would leave one unit: kept unless a sign can go
        if (mode == KEY && gone == 0 && !b8.empty()) {
          rsk_free(r.insert);
          r = rsk_press("", 0, (uint32_t)vk, mods, 0);
          ins = r.action == 2 && r.insert ? to_wide(r.insert) : std::wstring();
          plain = !ins.empty() && edit_fits(where, ins.size());
        }
        if (!plain) { target->Release(); target = nullptr; }
      }
      if (target) {
        g_last_key = GetTickCount();      // the report of this change is the keyboard's own
        bool handed = false;
        // Before Enter or Tab only while the program is still asking about the key: later the key has been acted on,
        // and typing sent then would land behind it.
        const bool in_time = mode != END_OF_LINE || t_line_end_asking;
        if (!ins.empty() && in_time && is_word_document(where) && moves_then == g_text_moves && !word_writes_plain()) {
          // What the key replaces is taken out first, where it stands; the new text follows as typing.
          bool clear = gone == 0;
          if (!clear && SUCCEEDED(target->SetText(ec, 0, L"", 0))) {
            clear = true;
            target->Collapse(ec, TF_ANCHOR_END);
            TF_SELECTION at = {};
            at.range = target; at.style.ase = TF_AE_NONE; at.style.fInterimChar = FALSE;
            clear = SUCCEEDED(ctx->SetSelection(ec, 1, &at));   // typing goes to the cursor: it must be here
          }
          // A window that stops taking messages part way (it is closing, or its queue is full) gets no more of the
          // text; writing the rest the plain way would put it in front of what is already on its way.
          size_t sent = 0;
          if (clear && mode == KEY && ins != L" " && has_no_letters(ins)) word_hide_sign_ask(where);   // a sign or digit
          while (clear && sent < ins.size() && PostMessageW(where, WM_CHAR, ins[sent], 1)) sent++;
          handed = sent > 0;                               // nothing is written a second time once a part is on its way
          if (handed && sent < ins.size()) trace("refused", 4, (long)sent, (long)ins.size());
          if (handed && mode == END_OF_LINE) t_line_end_handed = true;
        }
        // LibreOffice works off what the text service writes behind the key it is asking about: the Sakin of a word ended
        // with Enter stood at the start of the next line (measured 2 Jan 2027, Writer 5 of 5). So it goes to LibreOffice
        // as characters in its queue, which it takes whole by this message, and Enter or Tab follows them, as in Word.
        // Once the key is LibreOffice's nothing is written: it could only land on the next line or in the next cell.
        if (mode == END_OF_LINE && is_libreoffice_window(where)) {
          if (!in_time || gone != 0) ins.clear();
          size_t i = 0;
          while (i < ins.size()) {
            const bool pair = i + 1 < ins.size() && IS_SURROGATE_PAIR(ins[i], ins[i + 1]);
            const WPARAM one = pair ? 0x10000 + ((WPARAM)(ins[i] - 0xD800) << 10) + (ins[i + 1] - 0xDC00) : (WPARAM)ins[i];
            if (!PostMessageW(where, WM_UNICHAR, one, 1)) break;
            i += pair ? 2 : 1;
          }
          if (i) t_line_end_handed = true;
          handed = true;                                   // dealt with: never written the other way as well
        }
        if (is_word_document(where)) {                     // recording: the way taken, when it changes
          static thread_local int went = -1;
          if (went != (int)handed) { went = handed; trace("route", handed, (long)gone, mode); }
        }
        // PowerPoint treats Rohingya letters as left-to-right letters in its own layout, so two Rohingya words stood
        // left to right even in a right-to-left paragraph (tests 35 and 36, 2 Jan 2027: typed text and text put in
        // without the keyboard are stored the same). Allowed by Shofi Alom on 2 Jan 2027 for PowerPoint only: a
        // right-to-left mark goes in front of a Rohingya word that follows a Rohingya word and a space, so that
        // PowerPoint orders the words from the right. Nowhere else, not after English, not at the start of a line.
        if (!handed && gone == 0 && !ins.empty() && starts_rohingya(ins) && powerpoint_pane(where)) {
          const std::wstring w = to_wide(b8.c_str());
          const size_t n = w.size();
          if (n >= 3 && w[n - 1] == L' ' && w[n - 3] == 0xD803 && w[n - 2] >= 0xDD00 && w[n - 2] <= 0xDD3F) {
            ins.insert(0, 1, (WCHAR)0x200F);
            trace("pp-mark", 1, 0, 0);
          }
        }
        if (!handed) {
          const bool wake = gone == 0 && b8.empty() && in_windows_search() && starts_rohingya(ins) && box_is_empty(ec, target);
#ifdef RLI_RECORDER
          const int route = is_word_document(where) || is_excel_window(where) ? 0 : route_trial();
          const HRESULT put = route ? route_put(ctx, ec, target, ins, route, b8.empty())
                            : wake ? put_first_letter(ec, target, ins) : target->SetText(ec, 0, ins.c_str(), (LONG)ins.size());
#else
          const HRESULT put = wake ? put_first_letter(ec, target, ins) : target->SetText(ec, 0, ins.c_str(), (LONG)ins.size());
#endif
          if (FAILED(put)) trace("refused", 2, put, (long)ins.size());   // recording: the program did not take the text
          target->Collapse(ec, TF_ANCHOR_END);
          TF_SELECTION s2 = {};
          s2.range = target; s2.style.ase = TF_AE_NONE; s2.style.fInterimChar = FALSE;
          ctx->SetSelection(ec, 1, &s2);
        }
        if (sug) {
          if (unread) {
            std::wstring now = to_wide(b8.c_str());
            now.resize(now.size() > gone ? now.size() - gone : 0);
            now += ins;
            if (now.size() > 128) now.erase(0, now.size() - 128);
            sug->typed = now; sug->typed_in = where;
            if (!is_excel_window(where)) typed_watch();
          } else sug->typed.clear();
        }
        if (mode == KEY) {
          // The text before the cursor now: the old text minus what was deleted, plus what was inserted.
          std::wstring wb = to_wide(b8.c_str());
          wb.resize(wb.size() > gone ? wb.size() - gone : 0);
          show(ec, target, to_utf8(wb + ins));
          // Word: font, a second mark on one letter, and the direction of a sign or digit just typed
          word_after_key(GetFocus(), trailing_tone_marks(wb + ins) >= 2, has_no_letters(ins) ? ins.size() : 0,
                         !ins.empty() && !(ins.size() >= 2 && is_rohingya_at(ins, ins.size() - 2)));
        } else {
          if (sug) sug_hide(*sug);
          // A picked word that brings its space is a finished word, as when the space is typed.
          if (mode == PICK && !ins.empty() && !(ins.size() >= 2 && is_rohingya_at(ins, ins.size() - 2)))
            word_after_key(GetFocus(), false, 0, true);
        }
        target->Release();
      } else if (sug && mode != KEY) sug_hide(*sug);   // nothing could be put in: the row goes
    } else if (sug) sug_hide(*sug);
    rsk_free(r.insert);
    range->Release();
    return S_OK;
  }
};


// ---- Line direction: Rohingya lines start from the right, English lines from the left ----
// Windows lets the APP decide where a line starts (Word's Right-to-left button, Ctrl+Right Shift
// in Notepad and text boxes). So, when the keyboard is switched ON at an EMPTY line, it turns the line to the right
// with the program's own command (Word, Edit and RichEdit boxes); when it is switched OFF (to English) at an empty
// line, to the left. It presses no keys for this. Lines with text are never moved.
// Boxes that have one direction for the whole text (Notepad, simple text boxes) are only turned while still empty.
// Setting: HKCU\Software\Rohingya Language Institute\RLI Rohingya Phonetic, AutoDirection (DWORD), 0 = off. Default on.
static bool auto_direction_on() {
  DWORD v = 1, sz = sizeof v;
  if (RegGetValueW(HKEY_CURRENT_USER, CONFIG_KEY, L"AutoDirection", RRF_RT_REG_DWORD, nullptr, &v, &sz) != ERROR_SUCCESS) return true;
  return v != 0;
}
static bool toggle_is(const wchar_t *name, const wchar_t *val) {
  WCHAR b[8]; DWORD sz = sizeof b;
  if (RegGetValueW(HKEY_CURRENT_USER, L"Keyboard Layout\\Toggle", name, RRF_RT_REG_SZ, nullptr, b, &sz) != ERROR_SUCCESS) return false;
  return wcscmp(b, val) == 0;
}
// Whether Ctrl+Shift is the person's "switch language" or "switch keyboard layout" shortcut. A missing "Layout Hotkey" is Windows'
// default, Ctrl+Shift. The layout shortcut only matters while the keyboard sits under English next to the US
// keyboard (the fallback when Windows refuses its own language); on its own entry there is nothing to switch to.
static bool layout_hotkey_is_ctrl_shift() {
  if (LOWORD((UINT_PTR)GetKeyboardLayout(0)) != 0x0409) return false;
  WCHAR b[8]; DWORD sz = sizeof b;
  if (RegGetValueW(HKEY_CURRENT_USER, L"Keyboard Layout\\Toggle", L"Layout Hotkey", RRF_RT_REG_SZ, nullptr, b, &sz) != ERROR_SUCCESS) return true;
  return wcscmp(b, L"2") == 0;
}
static bool ctrl_shift_is_taken() {
  return toggle_is(L"Language Hotkey", L"2") || toggle_is(L"Hotkey", L"2") || layout_hotkey_is_ctrl_shift();
}
enum BoxKind { BOX_PLAIN, BOX_RICH, BOX_OTHER };
// A classic Windows text box gives the keyboard no text back through the text service (measured 29 Dec 2026: 0
// characters, so no automatic Sakin there). It is asked itself: the text before the cursor, the last of it.
// Empty for every other window, for a password or read-only box, while text is selected and for a very long text.
static bool is_classic_edit(HWND h) {
  // The class is "Edit", or "WindowsForms10.EDIT.app..." in a .NET program, which wraps the same box (measured).
  WCHAR c[96] = {};
  return h && GetClassNameW(h, c, 95) && (_wcsicmp(c, L"edit") == 0 || _wcsnicmp(c, L"WindowsForms10.EDIT.", 20) == 0);
}
static std::string edit_before(HWND h);
// Whether the box has room for `more` characters (it would cut what does not fit).
static bool edit_has_room(HWND h, size_t more) {
  const LRESULT room = SendMessageW(h, EM_GETLIMITTEXT, 0, 0);
  return room <= 0 || (LRESULT)GetWindowTextLengthW(h) + (LRESULT)more <= room;
}
// Whether `more` characters typed at the cursor fit. With text selected the typing replaces it: not judged.
static bool edit_fits(HWND h, size_t more) {
  DWORD from = 0, to = 0;
  SendMessageW(h, EM_GETSEL, (WPARAM)&from, (LPARAM)&to);
  const size_t selected = to > from ? to - from : 0;         // typing takes its place
  return more <= selected || edit_has_room(h, more - selected);
}
// A box of several lines that would be left exactly one unit short of full. Windows' text box crashes its program
// when Enter is pressed in that state (measured 29 Dec 2026, with the English keyboard too), so an automatic sign
// is never what brings it there.
static bool edit_leaves_one(HWND h, size_t more) {
  if (!(GetWindowLongPtrW(h, GWL_STYLE) & ES_MULTILINE)) return false;
  DWORD from = 0, to = 0;
  SendMessageW(h, EM_GETSEL, (WPARAM)&from, (LPARAM)&to);
  const LRESULT room = SendMessageW(h, EM_GETLIMITTEXT, 0, 0);
  return room > 0 && (LRESULT)GetWindowTextLengthW(h) - (LRESULT)(to > from ? to - from : 0) + (LRESULT)more == room - 1;
}
// Replaces the last `gone` characters before the cursor by `ins`, as one step. False when the box is not as it
// was read (text selected, the cursor elsewhere, no room): then nothing is changed.
static bool edit_replace(HWND h, size_t gone, const std::wstring &ins) {
  if (edit_before(h).empty()) return false;                 // the same checks as for reading
  DWORD from = 0, to = 0;
  SendMessageW(h, EM_GETSEL, (WPARAM)&from, (LPARAM)&to);
  if (from != to || from < gone || (ins.size() > gone && !edit_has_room(h, ins.size() - gone))) return false;
  SendMessageW(h, EM_SETSEL, (WPARAM)(from - gone), (LPARAM)from);
  DWORD a = 0, b = 0;
  SendMessageW(h, EM_GETSEL, (WPARAM)&a, (LPARAM)&b);
  if (a != from - gone || b != from) {                      // the box did not select what was asked: put back, left alone
    SendMessageW(h, EM_SETSEL, (WPARAM)from, (LPARAM)from);
    return false;
  }
  SendMessageW(h, EM_REPLACESEL, TRUE, (LPARAM)ins.c_str());
  trace("edit3", (long)gone, (long)ins.size(), 0);
  return true;
}
// Enter or Tab in such a box. What the text service writes there reaches the box only after the key that is
// being passed on, so the Sakin landed on the next line (measured 29 Dec 2026, 5 of 5). The box is given the
// sign itself, at once, as one step that Undo takes back.
static void edit_end_of_line(HWND h, bool enter) {
  const std::string before = edit_before(h);
  if (before.empty()) return;
  RskResult r = rsk_end_of_line(before.c_str(), 0);
  bool sent = false;
  if (r.action == 2 && r.delete_chars == 0 && r.insert) {
    const std::wstring ins = to_wide(r.insert);
    // Not into a box that is nearly full: it would cut the sign.
    // Room for the sign and, in a box of several lines, for what the key itself puts in after it (a line break,
    // a tab), and never so that exactly one unit is left (see edit_leaves_one).
    const size_t after = (GetWindowLongPtrW(h, GWL_STYLE) & ES_MULTILINE) ? (enter ? 2 : 1) : 0;
    sent = !ins.empty() && edit_has_room(h, ins.size() + after) && !edit_leaves_one(h, ins.size() + (enter ? after : 0));
    if (sent) SendMessageW(h, EM_REPLACESEL, TRUE, (LPARAM)ins.c_str());
  }
  trace("text3", (long)before.size(), r.action, sent);
  rsk_free(r.insert);
}
static std::string edit_before(HWND h) {
  if (!is_classic_edit(h) || !IsWindowUnicode(h)) return std::string();
  if (GetWindowThreadProcessId(h, nullptr) != GetCurrentThreadId()) return std::string();
  if ((GetWindowLongPtrW(h, GWL_STYLE) & (ES_PASSWORD | ES_READONLY)) || SendMessageW(h, EM_GETPASSWORDCHAR, 0, 0)) return std::string();
  const int all = GetWindowTextLengthW(h);
  if (all <= 0 || all > 30000) return std::string();
  DWORD from = 0, to = 0;
  SendMessageW(h, EM_GETSEL, (WPARAM)&from, (LPARAM)&to);
  std::wstring text((size_t)all + 1, L'\0');
  const int got = GetWindowTextW(h, &text[0], all + 1);
  if (got <= 0 || from > (DWORD)got || from != to) return std::string();   // with text selected: as before, nothing is read
  size_t start = from > 128 ? from - 128 : 0;
  if (start > 0 && start < from && text[start] >= 0xDC00 && text[start] <= 0xDFFF) start++;   // not from the middle of a letter
  trace("read3", (long)(from - start), 0, 0);
  return to_utf8(text.substr(start, from - start));
}
static BoxKind box_kind(HWND h);
// A RichEdit box that gives no text back through the text service (a .NET program's formatted box, measured
// 1 Jan 2027: the Sakin at the end of a word was missing there) is asked itself, like the classic box above.
static std::string rich_before(HWND h) {
  if (box_kind(h) != BOX_RICH || GetWindowThreadProcessId(h, nullptr) != GetCurrentThreadId()) return std::string();
  if (GetWindowLongPtrW(h, GWL_STYLE) & (ES_PASSWORD | ES_READONLY)) return std::string();
  CHARRANGE at = {};
  SendMessageW(h, EM_EXGETSEL, 0, (LPARAM)&at);
  if (at.cpMin <= 0 || at.cpMin != at.cpMax) return std::string();          // at the start, or text selected: nothing is read
  WCHAR text[130] = {};
  TEXTRANGEW part = {};
  part.chrg.cpMin = at.cpMin > 128 ? at.cpMin - 128 : 0;
  part.chrg.cpMax = at.cpMin;
  part.lpstrText = text;
  const LRESULT got = SendMessageW(h, EM_GETTEXTRANGE, 0, (LPARAM)&part);
  if (got <= 0 || got > 128) return std::string();
  size_t start = 0;
  if (text[0] >= 0xDC00 && text[0] <= 0xDFFF) start = 1;                    // not from the middle of a letter
  trace("read5", (long)(got - (LRESULT)start), 0, 0);
  return to_utf8(std::wstring(text + start, (size_t)got - start));
}
static BoxKind box_kind(HWND h) {
  WCHAR c[64] = {}; if (!h || !GetClassNameW(h, c, 63)) return BOX_OTHER;
  for (WCHAR *q = c; *q; q++) *q = (WCHAR)towlower(*q);
  if (wcsstr(c, L"richedit")) {
    LRESULT mode = SendMessageW(h, EM_GETTEXTMODE, 0, 0);
    return (mode & TM_PLAINTEXT) ? BOX_PLAIN : BOX_RICH;    // Notepad is a plain-text RichEdit box
  }
  if (wcscmp(c, L"edit") == 0) return BOX_PLAIN;
  return BOX_OTHER;                                         // everything else: Word has its own command, other programs are left as they are
}
// A classic password box: it says so itself, by its style or by the character it shows for each letter.
static bool box_is_secret(HWND h) {
  if (!h || GetWindowThreadProcessId(h, nullptr) != GetCurrentThreadId()) return false;
  if (!is_classic_edit(h) && box_kind(h) == BOX_OTHER) return false;
  return (GetWindowLongPtrW(h, GWL_STYLE) & ES_PASSWORD) || SendMessageW(h, EM_GETPASSWORDCHAR, 0, 0);
}
// For RichEdit boxes: is the line with the cursor empty?
static bool rich_line_empty(HWND h) {
  CHARRANGE cr = {}; SendMessageW(h, EM_EXGETSEL, 0, (LPARAM)&cr);
  LRESULT line = SendMessageW(h, EM_EXLINEFROMCHAR, 0, cr.cpMin);
  LRESULT idx = SendMessageW(h, EM_LINEINDEX, line, 0);
  return idx >= 0 && SendMessageW(h, EM_LINELENGTH, idx, 0) == 0;
}
static struct {
  HWND target = nullptr; bool rtl = false; DWORD until = 0; UINT_PTR timer = 0;
} g_dir;
static bool any_modifier_down() {
  const int k[] = {VK_SHIFT, VK_CONTROL, VK_MENU, VK_LWIN, VK_RWIN};
  for (int v : k) if (GetAsyncKeyState(v) & 0x8000) return true;
  return false;
}
static bool is_line_end(WCHAR c);
// ---- Microsoft Word: its own paragraph-direction command ----
// Word ignores Ctrl+Right Shift unless a right-to-left language is enabled in Office, but its object model's
// Selection.RtlPara / LtrPara work on every installation. The keyboard runs inside Word's process and thread, so it
// reaches that object model through the document window (AccessibleObjectFromWindow with OBJID_NATIVEOM, the route
// Microsoft documents for in-process add-ins). Only an empty paragraph with nothing selected is ever changed; any
// failure (protected view, read-only document, older Word, no object model) leaves the text untouched.
// On a Rohingya line the paragraph also gets the keyboard's font, because Word otherwise draws Rohingya Script in a
// fallback font that does not join the letters. Direction and font are one step for Undo, so one Ctrl+Z takes both back.
static HRESULT disp_call(IDispatch *d, const wchar_t *name, WORD kind, VARIANT *out, VARIANT *arg = nullptr) {
  if (!d) return E_POINTER;
  DISPID id; LPOLESTR n = const_cast<LPOLESTR>(name);
  HRESULT hr = d->GetIDsOfNames(IID_NULL, &n, 1, LOCALE_USER_DEFAULT, &id);
  if (FAILED(hr)) return hr;
  DISPPARAMS dp = {arg, nullptr, arg ? 1u : 0u, 0};
  VARIANT tmp; VariantInit(&tmp);
  hr = d->Invoke(id, IID_NULL, LOCALE_USER_DEFAULT, kind, &dp, out ? out : &tmp, nullptr, nullptr);
  VariantClear(&tmp);
  return hr;
}
static IDispatch *disp_get(IDispatch *d, const wchar_t *name, VARIANT *arg = nullptr) {
  VARIANT v; VariantInit(&v);
  WORD kind = arg ? (DISPATCH_PROPERTYGET | DISPATCH_METHOD) : DISPATCH_PROPERTYGET;
  if (FAILED(disp_call(d, name, kind, &v, arg)) || v.vt != VT_DISPATCH || !v.pdispVal) { VariantClear(&v); return nullptr; }
  return v.pdispVal;   // the caller releases it
}
static bool is_word_document(HWND h) {
  WCHAR c[16] = {};
  return h && GetClassNameW(h, c, 15) && wcscmp(c, L"_WwG") == 0;
}
// Setting: HKCU\Software\Rohingya Language Institute\RLI Rohingya Phonetic, WordFont (string). Default RLI Sans.
static std::wstring word_font() {
  WCHAR v[64] = {}; DWORD sz = sizeof v;
  if (RegGetValueW(HKEY_CURRENT_USER, CONFIG_KEY, L"WordFont", RRF_RT_REG_SZ, nullptr, v, &sz) == ERROR_SUCCESS && v[0]) return v;
  return L"RLI Sans";
}
static bool disp_put_str(IDispatch *d, const wchar_t *name, const wchar_t *value) {
  if (!d) return false;
  DISPID id; LPOLESTR n = const_cast<LPOLESTR>(name);
  if (FAILED(d->GetIDsOfNames(IID_NULL, &n, 1, LOCALE_USER_DEFAULT, &id))) return false;
  VARIANT arg; VariantInit(&arg); arg.vt = VT_BSTR; arg.bstrVal = SysAllocString(value);
  DISPID put = DISPID_PROPERTYPUT;
  DISPPARAMS dp = {&arg, &put, 1, 1};
  HRESULT hr = d->Invoke(id, IID_NULL, LOCALE_USER_DEFAULT, DISPATCH_PROPERTYPUT, &dp, nullptr, nullptr, nullptr);
  VariantClear(&arg);
  return SUCCEEDED(hr);
}
static bool disp_get_long(IDispatch *d, const wchar_t *name, long &out) {
  VARIANT v; VariantInit(&v);
  bool ok = SUCCEEDED(disp_call(d, name, DISPATCH_PROPERTYGET, &v)) && v.vt == VT_I4;
  if (ok) out = v.lVal;
  VariantClear(&v);
  return ok;
}
static bool disp_put_long(IDispatch *d, const wchar_t *name, long value) {
  if (!d) return false;
  DISPID id; LPOLESTR n = const_cast<LPOLESTR>(name);
  if (FAILED(d->GetIDsOfNames(IID_NULL, &n, 1, LOCALE_USER_DEFAULT, &id))) return false;
  VARIANT arg; VariantInit(&arg); arg.vt = VT_I4; arg.lVal = value;
  DISPID put = DISPID_PROPERTYPUT;
  DISPPARAMS dp = {&arg, &put, 1, 1};
  return SUCCEEDED(d->Invoke(id, IID_NULL, LOCALE_USER_DEFAULT, DISPATCH_PROPERTYPUT, &dp, nullptr, nullptr, nullptr));
}
static bool disp_get_str(IDispatch *d, const wchar_t *name, std::wstring &out) {
  VARIANT v; VariantInit(&v);
  bool ok = SUCCEEDED(disp_call(d, name, DISPATCH_PROPERTYGET, &v)) && v.vt == VT_BSTR;
  if (ok) out = v.bstrVal ? v.bstrVal : L"";
  VariantClear(&v);
  return ok;
}
// A font Word is told to use for Rohingya but that has no Rohingya letters (Times New Roman, Calibri ...) makes Word
// borrow another font for them, Windows' "Sans Serif Collection", which Word does not join (found 23 Dec 2026). Such a font is replaced by ours for the
// right-to-left text only; a font that has Rohingya letters is the person's choice and is never replaced.
// Windows' own fallback font. It is never the person's choice: Word writes its name into the text by itself, so it is
// neither kept for Rohingya nor put back as the font a line had before.
static bool is_fallback_font(const std::wstring &name) { return _wcsicmp(name.c_str(), L"Sans Serif Collection") == 0; }
static bool font_has_rohingya(const std::wstring &name) {
  static std::map<std::wstring, bool> known;
  static SRWLOCK known_lock = SRWLOCK_INIT;              // asked from every thread the keyboard runs on
  if (name.empty()) return true;                         // mixed fonts: left as they are
  // Windows' hidden fallback font. Word writes its name into the text itself when the person picks a font without
  // Rohingya letters (seen 23 Dec 2026: Times New Roman became "Sans Serif Collection"); Word does not join with it.
  if (is_fallback_font(name)) return false;
  AcquireSRWLockShared(&known_lock);
  auto it = known.find(name);
  const bool found = it != known.end(), value = found && it->second;
  ReleaseSRWLockShared(&known_lock);
  if (found) return value;
  bool has = false;
  HDC dc = CreateCompatibleDC(nullptr);
  LOGFONTW lf = {}; lf.lfHeight = -20; lf.lfCharSet = DEFAULT_CHARSET;
  wcsncpy(lf.lfFaceName, name.c_str(), LF_FACESIZE - 1);
  HFONT f = dc ? CreateFontIndirectW(&lf) : nullptr;
  if (f) {
    HGDIOBJ old = SelectObject(dc, f);
    WCHAR face[LF_FACESIZE] = {};
    GetTextFaceW(dc, LF_FACESIZE, face);
    if (_wcsicmp(face, name.c_str()) == 0) {             // not installed: Windows gave another font, so it borrows too
      const DWORD CMAP = 0x70616D63;                     // "cmap", as GetFontData wants the tag
      DWORD size = GetFontData(dc, CMAP, 0, nullptr, 0);
      if (size != GDI_ERROR && size > 0 && size < (1u << 24)) {
        std::vector<unsigned char> t(size);
        if (GetFontData(dc, CMAP, 0, t.data(), size) == size) has = fontcmap::has_char(t.data(), size, 0x10D10);
      }
    }
    SelectObject(dc, old);
    DeleteObject(f);
  }
  if (dc) DeleteDC(dc);
  AcquireSRWLockExclusive(&known_lock);
  known[name] = has;
  ReleaseSRWLockExclusive(&known_lock);
  return has;
}
// Gives every stretch of Rohingya text in the range our font where its right-to-left font has no Rohingya letters.
// Returns the number of stretches changed. Positions are checked against the text before anything is changed.
// The change is an undo step of its own, or part of the caller's when `shared` and `shared_open` are given.
static int word_fix_rohingya_font(IDispatch *range, IDispatch *app, IDispatch **shared = nullptr, bool *shared_open = nullptr, int most = 500) {
  std::wstring text;
  long start = 0;
  if (!range || !disp_get_str(range, L"Text", text) || !disp_get_long(range, L"Start", start)) return 0;
  const std::wstring ours = word_font();
  IDispatch *own = nullptr; bool own_open = false;
  IDispatch *&undo = shared ? *shared : own;
  bool &grouped = shared_open ? *shared_open : own_open;
  int changed = 0, runs = 0;
  long cells = 0;                        // the end of a table cell is two characters of the text and one place in Word
  for (size_t i = 0; i < text.size() && runs < most;) {
    if (!is_rohingya_at(text, i)) { if (text[i] == 7) cells++; i++; continue; }
    size_t j = i;
    while (j < text.size() && (is_rohingya_at(text, j) || text[j] == 0x200C || text[j] == 0x200D)) j += is_rohingya_at(text, j) ? 2 : 1;
    runs++;
    IDispatch *part = disp_get(range, L"Duplicate");
    std::wstring check, bi;
    if (part && disp_put_long(part, L"Start", start + (long)i - cells) && disp_put_long(part, L"End", start + (long)j - cells) &&
        disp_get_str(part, L"Text", check) && check == text.substr(i, j - i)) {
      IDispatch *font = disp_get(part, L"Font");
      if (font && disp_get_str(font, L"NameBi", bi) && !font_has_rohingya(bi)) {
        if (!undo && app && (undo = disp_get(app, L"UndoRecord"))) {
          VARIANT name; VariantInit(&name); name.vt = VT_BSTR; name.bstrVal = SysAllocString(shared ? L"Typing direction" : L"Rohingya font");
          grouped = SUCCEEDED(disp_call(undo, L"StartCustomRecord", DISPATCH_METHOD, nullptr, &name));
          VariantClear(&name);
        }
        if (disp_put_str(font, L"NameBi", ours.c_str())) changed++;
      } else if (font && bi.empty()) {
        // The fonts differ inside the stretch (letters were added to a finished word): letter by letter.
        for (size_t c = i; c < j; c += is_rohingya_at(text, c) ? 2 : 1) {
          if (!is_rohingya_at(text, c)) continue;
          IDispatch *one = disp_put_long(part, L"Start", start + (long)c - cells) && disp_put_long(part, L"End", start + (long)c + 2 - cells)
                             ? disp_get(part, L"Font") : nullptr;
          std::wstring has;
          if (one && disp_get_str(one, L"NameBi", has) && !has.empty() && !font_has_rohingya(has)) {
            if (!undo && app && (undo = disp_get(app, L"UndoRecord"))) {
              VARIANT name; VariantInit(&name); name.vt = VT_BSTR; name.bstrVal = SysAllocString(shared ? L"Typing direction" : L"Rohingya font");
              grouped = SUCCEEDED(disp_call(undo, L"StartCustomRecord", DISPATCH_METHOD, nullptr, &name));
              VariantClear(&name);
            }
            if (disp_put_str(one, L"NameBi", ours.c_str())) changed++;
          }
          if (one) one->Release();
        }
      }
      if (font) font->Release();
    }
    if (part) part->Release();
    i = j;
  }
  if (own_open) disp_call(own, L"EndCustomRecord", DISPATCH_METHOD, nullptr);
  if (own) own->Release();
  return changed;
}
// The document's main text when it is not too long, else the paragraph at the cursor, gets our font where needed.
static void word_fix_fonts_near(IDispatch *window, IDispatch *sel) {
  IDispatch *app = disp_get(window, L"Application");
  IDispatch *doc = disp_get(window, L"Document");
  IDispatch *all = doc ? disp_get(doc, L"Content") : nullptr;
  long end = 0, story = 1;   // the document's Content is its main text only; a text box, header ... is fixed where typed
  disp_get_long(sel, L"StoryType", story);
  if (story == 1 && all && disp_get_long(all, L"End", end) && end <= 50000) word_fix_rohingya_font(all, app);
  else {
    VARIANT one; VariantInit(&one); one.vt = VT_I4; one.lVal = 1;
    IDispatch *paras = disp_get(sel, L"Paragraphs");
    IDispatch *para = paras ? disp_get(paras, L"Item", &one) : nullptr;
    IDispatch *range = para ? disp_get(para, L"Range") : nullptr;
    word_fix_rohingya_font(range, app);
    if (range) range->Release();
    if (para) para->Release();
    if (paras) paras->Release();
  }
  if (all) all->Release();
  if (doc) doc->Release();
  if (app) app->Release();
}
static bool word_is_caret(IDispatch *sel) {     // a blinking cursor, no text selected
  VARIANT type; VariantInit(&type);
  bool caret = SUCCEEDED(disp_call(sel, L"Type", DISPATCH_PROPERTYGET, &type)) && type.vt == VT_I4 && type.lVal == 1;  // wdSelectionIP
  VariantClear(&type);
  return caret;
}
static bool word_paragraph_is_empty(IDispatch *sel) {
  if (!word_is_caret(sel)) return false;
  bool empty = false;
  VARIANT one; VariantInit(&one); one.vt = VT_I4; one.lVal = 1;
  IDispatch *paras = disp_get(sel, L"Paragraphs");
  IDispatch *para = paras ? disp_get(paras, L"Item", &one) : nullptr;
  IDispatch *range = para ? disp_get(para, L"Range") : nullptr;
  std::wstring text;
  if (range && disp_get_str(range, L"Text", text)) {
    empty = true;
    for (WCHAR c : text) if (!is_line_end(c)) { empty = false; break; }
  }
  if (range) range->Release();
  if (para) para->Release();
  if (paras) paras->Release();
  return empty;
}
// The paragraph at the cursor already has this direction and (right-to-left) our font: nothing to do, so no second
// entry is added to Word's undo list.
static bool word_already_set(IDispatch *sel, bool rtl) {
  bool same = false;
  IDispatch *pf = disp_get(sel, L"ParagraphFormat");
  VARIANT order; VariantInit(&order);
  if (pf && SUCCEEDED(disp_call(pf, L"ReadingOrder", DISPATCH_PROPERTYGET, &order)) && order.vt == VT_I4)
    same = order.lVal == (rtl ? 0 : 1);                  // wdReadingOrderRtl = 0, wdReadingOrderLtr = 1
  VariantClear(&order);
  if (pf) pf->Release();
  if (same && rtl) {
    IDispatch *font = disp_get(sel, L"Font");
    std::wstring bi;
    same = font && disp_get_str(font, L"NameBi", bi) && font_has_rohingya(bi);
    if (font) font->Release();
  }
  return same;
}
// Word's own object for the document window (Word's documented route for programs inside Word).
// The program's own object for a window of its document (Word, Excel), or null.
static IDispatch *native_object(HWND h) {
  typedef HRESULT(WINAPI * AOFW)(HWND, DWORD, REFIID, void **);
  static AOFW aofw = nullptr; static bool looked = false;
  if (!looked) { looked = true; HMODULE m = LoadLibraryW(L"oleacc.dll"); if (m) aofw = (AOFW)GetProcAddress(m, "AccessibleObjectFromWindow"); }
  IDispatch *window = nullptr;
  if (!aofw || !h || FAILED(aofw(h, (DWORD)OBJID_NATIVEOM, IID_IDispatch, (void **)&window))) return nullptr;
  return window;
}
static IDispatch *word_window(HWND h) { return is_word_document(h) ? native_object(h) : nullptr; }
// Excel, with a cell selected but not yet open for typing: the first character that arrives opens the cell, and
// Excel keeps only the second half of it when it is a two-unit character, as every Rohingya letter is. Excel does
// this to such a character from any source (measured 23 Dec 2026 with this keyboard off: 9 of 10 cells). A space
// arrives whole and letters typed after it stay whole. So the cell is first opened the way a typed space opens it,
// the space is taken out again, and the key is then typed into the open, empty cell.
// Only when Excel says that cells are what is selected: the same window has the focus while a picture or a shape is
// selected, and the key that takes the space out would delete a picture.
static bool is_excel_sheet(HWND h) {   // the sheet itself has the focus: no cell is open for typing
  WCHAR c[16] = {};
  return h && GetClassNameW(h, c, 15) && wcscmp(c, L"EXCEL7") == 0;
}
static bool excel_cells_selected(HWND h) {
  if (!is_excel_sheet(h)) return false;
  IDispatch *window = native_object(h);
  IDispatch *sel = window ? disp_get(window, L"Selection") : nullptr;
  LPOLESTR address = const_cast<LPOLESTR>(L"Address"); DISPID id = 0;   // a property only a range of cells has
  bool cells = sel && SUCCEEDED(sel->GetIDsOfNames(IID_NULL, &address, 1, LOCALE_USER_DEFAULT, &id));
  if (cells) {   // a protected sheet answers a key with a warning box: the key is left to Excel as it is
    IDispatch *sheet = disp_get(sel, L"Worksheet");
    VARIANT guarded; VariantInit(&guarded);
    cells = sheet && SUCCEEDED(disp_call(sheet, L"ProtectContents", DISPATCH_PROPERTYGET, &guarded)) &&
            guarded.vt == VT_BOOL && guarded.boolVal == VARIANT_FALSE;
    VariantClear(&guarded);
    if (sheet) sheet->Release();
  }
  if (sel) sel->Release();
  if (window) window->Release();
  return cells;
}
// The sheet window also has the focus while the cursor stands in the text of a shape or a text box. Excel then has
// no use of its own for a right Alt key, and the sign belongs in that text. What is selected tells the cases apart:
// a range of cells has an address; a shape or text box that can hold text has none but has characters; a picture
// has neither. Only the middle case is taken. When Excel gives no clear answer the key stays
// Excel's.
static bool excel_shape_selected(HWND h) {
  if (!is_excel_sheet(h)) return false;
  IDispatch *window = native_object(h);
  IDispatch *sel = window ? disp_get(window, L"Selection") : nullptr;
  LPOLESTR address = const_cast<LPOLESTR>(L"Address"), characters = const_cast<LPOLESTR>(L"Characters"); DISPID id = 0;
  const bool shape = sel && sel->GetIDsOfNames(IID_NULL, &address, 1, LOCALE_USER_DEFAULT, &id) == DISP_E_UNKNOWNNAME &&
                     SUCCEEDED(sel->GetIDsOfNames(IID_NULL, &characters, 1, LOCALE_USER_DEFAULT, &id));
  if (sel) sel->Release();
  if (window) window->Release();
  return shape;
}
// Excel switches the keyboard off for a moment while a cell opens this way and Windows' own step is then undone
// (measured 1 Jan 2027, Excel 2024: off and on again right after the change to the cell's window). A key that
// arrives in that moment is typed by the English keyboard: the first letter of the cell came out English 15 of 15.
// So only the opening is sent at once. What takes the space out, and the key itself, follow when the cell is open
// and the keyboard is on in it again; keys pressed meanwhile wait behind the first, in their order.
struct CellKeys {
  UINT_PTR timer; DWORD since; LONG offs_then; int n; bool opened;
  HWND sheet; WORD first; DWORD sent_at;       // the sheet, the first key and when it was sent on
  struct Key { WORD vk, scan; bool extended; } key[16];
};
static thread_local CellKeys g_cell = {};
static thread_local LONG g_keyboard_offs = 0;      // how often the keyboard has been switched off in this thread
static bool keyboard_on_here();
static void CALLBACK cell_keys_timer(HWND, UINT, UINT_PTR id, DWORD) {
  if (id != g_cell.timer) { KillTimer(nullptr, id); return; }
  WCHAR c[16] = {};
  const HWND f = GetFocus();
  const bool open = f && GetClassNameW(f, c, 15) && wcscmp(c, L"EXCEL6") == 0;
  const DWORD waited = GetTickCount() - g_cell.since;
  // Ready: the cell is open, the keyboard is on, and either it has been off and on again or enough time has gone
  // by for a cell that opens without that.
  const bool ready = open && keyboard_on_here() && (g_keyboard_offs != g_cell.offs_then || waited >= 150);
  // The waiting keys belong to this cell of this sheet and go nowhere else. When the typing has moved to another
  // window or another program meanwhile (a click, Alt+Tab, a box that opened), they are dropped, not sent on.
  const HWND front = GetForegroundWindow();
  // The same when the cell has been open and is shut again (Escape or Enter came first), and when it has not
  // opened within a second: a key is never typed late onto the sheet.
  if (open) g_cell.opened = true;
  const bool here = f && front && GetWindowThreadProcessId(front, nullptr) == GetCurrentThreadId() &&
                    (open || (f == g_cell.sheet && !g_cell.opened && waited < 1000));
  if (here && !ready && waited < 1000) return;
  KillTimer(nullptr, g_cell.timer); g_cell.timer = 0; InterlockedDecrement(&g_refs);
  if (!here) { trace("cell-keys", -1, (long)waited, g_cell.n); g_cell.n = 0; return; }
  INPUT in[2 + 2 * 16] = {};
  int n = 0;
  if (open) {              // the space that opened the cell goes; on a cell still shut the same key would empty the cell
    in[n].type = INPUT_KEYBOARD; in[n++].ki.wVk = VK_BACK;
    in[n].type = INPUT_KEYBOARD; in[n].ki.wVk = VK_BACK; in[n++].ki.dwFlags = KEYEVENTF_KEYUP;
  }
  for (int i = 0; i < g_cell.n; i++) {
    const CellKeys::Key &k = g_cell.key[i];
    const DWORD flags = k.extended ? KEYEVENTF_EXTENDEDKEY : 0;
    in[n].type = INPUT_KEYBOARD; in[n].ki.wVk = k.vk; in[n].ki.wScan = k.scan; in[n++].ki.dwFlags = flags;
    in[n].type = INPUT_KEYBOARD; in[n].ki.wVk = k.vk; in[n].ki.wScan = k.scan; in[n++].ki.dwFlags = flags | KEYEVENTF_KEYUP;
  }
  g_cell.n = 0; g_cell.sent_at = GetTickCount();
  trace("cell-keys", open, (long)waited, n);
  SendInput((UINT)n, in, sizeof(INPUT));
}
static bool cell_keys_wait() { return g_cell.timer != 0; }
// A key that is not a letter pressed while keys wait (Escape, Enter, Tab, an arrow, a shortcut): the person has
// gone on to something else, and what waits is dropped rather than typed behind it.
static void cell_keys_drop(long why) {
  if (!g_cell.timer) return;
  KillTimer(nullptr, g_cell.timer); g_cell.timer = 0; InterlockedDecrement(&g_refs);
  trace("cell-keys", -2, why, g_cell.n);
  g_cell.n = 0;
}
static bool cell_keys_add(WPARAM vk, LPARAM key) {       // a key pressed while the first one waits: behind it
  if (g_cell.n >= 16) return false;
  g_cell.key[g_cell.n++] = { (WORD)vk, (WORD)((key >> 16) & 0xFF), (key & (1L << 24)) != 0 };
  return true;
}
static bool open_excel_cell_then_key(HWND h, WPARAM vk, LPARAM key) {
  const DWORD now = GetTickCount();
  if (cell_keys_wait()) return cell_keys_add(vk, key);
  if (h == g_cell.sheet && vk == g_cell.first && now - g_cell.sent_at < 200) return false;   // our own key back, the cell still shut: typed as it is
  g_cell.timer = SetTimer(nullptr, 0, USER_TIMER_MINIMUM, cell_keys_timer);
  if (!g_cell.timer) return false;
  InterlockedIncrement(&g_refs);
  g_cell.since = now; g_cell.offs_then = g_keyboard_offs; g_cell.n = 0; g_cell.opened = false;
  g_cell.sheet = h; g_cell.first = (WORD)vk; g_cell.sent_at = now - 1000;
  cell_keys_add(vk, key);
  INPUT in[2] = {};
  for (INPUT &i : in) i.type = INPUT_KEYBOARD;
  in[0].ki.wScan = L' ';    in[0].ki.dwFlags = KEYEVENTF_UNICODE;
  in[1].ki.wScan = L' ';    in[1].ki.dwFlags = KEYEVENTF_UNICODE | KEYEVENTF_KEYUP;
  if (SendInput(2, in, sizeof(INPUT)) == 2) return true;
  KillTimer(nullptr, g_cell.timer); g_cell.timer = 0; g_cell.n = 0; InterlockedDecrement(&g_refs);
  return false;
}
// Word's Selection, but only when it is where the cursor really is. In Word's comment box the cursor is in the comment
// while Selection still stands on the page: a command run on it then changes the page and pulls the cursor out of the
// box (real typing, 23 Dec 2026). There Word cannot tell the paragraph's direction of the Selection, and that is the
// sign used: without a readable direction nothing in Word is read or changed. The caller releases the result.
static IDispatch *word_selection(IDispatch *window) {
  IDispatch *sel = window ? disp_get(window, L"Selection") : nullptr;
  IDispatch *pf = sel ? disp_get(sel, L"ParagraphFormat") : nullptr;
  VARIANT order; VariantInit(&order);
  const bool usable = pf && SUCCEEDED(disp_call(pf, L"ReadingOrder", DISPATCH_PROPERTYGET, &order)) && order.vt == VT_I4;
  VariantClear(&order);
  if (pf) pf->Release();
  if (!usable && sel) { sel->Release(); sel = nullptr; }
  return sel;
}
// The paragraph the cursor is in (Selection.Paragraphs(1).Range); the caller releases it.
static IDispatch *word_caret_paragraph(IDispatch *sel) {
  VARIANT one; VariantInit(&one); one.vt = VT_I4; one.lVal = 1;
  IDispatch *paras = disp_get(sel, L"Paragraphs");
  IDispatch *para = paras ? disp_get(paras, L"Item", &one) : nullptr;
  IDispatch *range = para ? disp_get(para, L"Range") : nullptr;
  if (para) para->Release();
  if (paras) paras->Release();
  return range;
}
static bool word_paragraph_is_ltr(IDispatch *range) {
  IDispatch *pf = range ? disp_get(range, L"ParagraphFormat") : nullptr;
  VARIANT order; VariantInit(&order);
  bool ltr = pf && SUCCEEDED(disp_call(pf, L"ReadingOrder", DISPATCH_PROPERTYGET, &order)) && order.vt == VT_I4 && order.lVal == 1;
  VariantClear(&order);
  if (pf) pf->Release();
  return ltr;
}
// Typed characters take the font of the cursor's own font places, not the right-to-left one: with a font there that
// has no Rohingya letters Word draws them in its fallback font (measured 30 Dec 2026). Before Rohingya is typed
// those places take the Rohingya font too. The font English had is handed back in `english`, to be put back when the
// keyboard is switched off; Word's fallback font is never handed back as that font. The last such font of a window
// is kept as well, for a line that took the Rohingya font over from the line above.
static struct { HWND window = nullptr; std::wstring font; } g_english;
static bool word_own_font_for_typing(HWND h, IDispatch *font, const std::wstring &rohingya, std::wstring &english) {
  std::wstring ascii, other;
  bool changed = false;
  if (disp_get_str(font, L"NameAscii", ascii) && !font_has_rohingya(ascii) && disp_put_str(font, L"NameAscii", rohingya.c_str())) {
    english = is_fallback_font(ascii) ? L"" : ascii; changed = true;
    if (!english.empty()) { g_english.window = h; g_english.font = english; }
  }
  if (disp_get_str(font, L"NameOther", other) && !font_has_rohingya(other)) disp_put_str(font, L"NameOther", rohingya.c_str());
  return changed;
}
static bool word_caret_inside_word(IDispatch *sel);
static bool word_caret_inside_rohingya(IDispatch *sel);
// Recording only: the three font places and the mark of a cursor or stretch as one number (hundreds: own font,
// tens: other font, ones: right-to-left font; 1 ours, 2 Windows' fallback font, 3 another font, 4 mixed, 0 not read).
static long trace_fonts(IDispatch *font) {
  if (!trace_on() || !font) return -1;
  const std::wstring ours = word_font();
  long code = 0;
  for (const wchar_t *place : {L"NameAscii", L"NameOther", L"NameBi"}) {
    std::wstring name;
    const long one = !disp_get_str(font, place, name) ? 0 : name.empty() ? 4 : name == ours ? 1 : is_fallback_font(name) ? 2 : 3;
    code = code * 10 + one;
  }
  return code;
}
// Checked at each Rohingya key in Word: where the paragraph at the cursor is (text box, header ... included), and whether it must be looked at
// again although it was already handled: the person has since chosen a font without Rohingya letters, or a style
// (Heading 1, Title ...) has turned a Rohingya-only paragraph left-to-right.
static bool word_caret_needs_check(HWND h, long long &para_at) {
  IDispatch *window = word_window(h);
  IDispatch *sel = word_selection(window);
  IDispatch *font = sel ? disp_get(sel, L"Font") : nullptr;
  IDispatch *range = sel ? word_caret_paragraph(sel) : nullptr;
  std::wstring bi, own, text;
  bool again = font && disp_get_str(font, L"NameBi", bi) && !font_has_rohingya(bi);
  if (!again && font && disp_get_str(font, L"NameAscii", own) && !font_has_rohingya(own) &&
      (!word_caret_inside_word(sel) || word_caret_inside_rohingya(sel))) again = true;
  para_at = -1;
  long story = 0, start = 0;   // the main text, a text box, a header ... each counts its positions from 0
  if (sel) disp_get_long(sel, L"StoryType", story);
  if (range) {
    if (disp_get_long(range, L"Start", start)) para_at = ((long long)story << 32) | (unsigned long)start;
    const bool read = disp_get_str(range, L"Text", text);
    if (!again && read && word_paragraph_is_ltr(range) && rohingya_only(text)) again = true;
    long at = 0;
    g_word_before.window = nullptr;
    if (read && story != 1 && para_at >= 0 && word_is_caret(sel) && disp_get_long(sel, L"Start", at) && at >= start &&
        (size_t)(at - start) <= text.size()) {
      std::wstring before = text.substr(0, (size_t)(at - start));
      if (before.size() > 128) before.erase(0, before.size() - 128);
      g_word_before.window = h; g_word_before.at = GetTickCount(); g_word_before.text = before;
    }
  }
  trace("need", again, story, trace_fonts(font));
  if (range) range->Release();
  if (font) font->Release();
  if (sel) sel->Release();
  if (window) window->Release();
  return again;
}
// Marking text needs it selected for a moment. When the person then takes the marking back with Ctrl+Z, Word leaves
// that text selected, and the next key would replace it (real typing, 23 Dec 2026). So the place of the last marking
// is remembered, and after Ctrl+Z a selection left inside it is put back to the cursor the person had.
static struct {
  bool active = false; long story = 0, first = 0, last = 0, cursor = 0;
  bool fresh = false; long marked_first = 0, marked_last = 0;   // no key since; the stretch marked last
} g_repair;
static void word_note_repair(IDispatch *sel, long first, long last, long cursor, long marked_first, long marked_last) {
  g_repair.active = g_repair.fresh = disp_get_long(sel, L"StoryType", g_repair.story);
  g_repair.first = first; g_repair.last = last; g_repair.cursor = cursor;
  g_repair.marked_first = marked_first; g_repair.marked_last = marked_last;
}
// The Undo button gives the keyboard no key to see. So the first key after a marking checks once: if exactly the
// stretch marked last is selected, the marking was taken back with the button, and the cursor is put back before the
// letter goes in.
static void word_cursor_before_key(HWND h) {
  IDispatch *window = word_window(h);
  IDispatch *sel = word_selection(window);
  long story = 0, start = 0, end = 0;
  if (sel && !word_is_caret(sel) && disp_get_long(sel, L"StoryType", story) && story == g_repair.story &&
      disp_get_long(sel, L"Start", start) && disp_get_long(sel, L"End", end) &&
      start == g_repair.marked_first && end == g_repair.marked_last) {
    const long to = g_repair.cursor >= start && g_repair.cursor <= g_repair.last ? g_repair.cursor : end;
    if (disp_put_long(sel, L"Start", to)) disp_put_long(sel, L"End", to);
  }
  if (sel) sel->Release();
  if (window) window->Release();
}
static void word_cursor_after_undo(HWND h) {
  if (!g_repair.active) return;
  IDispatch *window = word_window(h);
  IDispatch *sel = word_selection(window);
  long story = 0, start = 0, end = 0;
  if (sel && !word_is_caret(sel) && disp_get_long(sel, L"StoryType", story) && story == g_repair.story &&
      disp_get_long(sel, L"Start", start) && disp_get_long(sel, L"End", end) && start >= g_repair.first && end <= g_repair.last) {
    const long to = g_repair.cursor >= start && g_repair.cursor <= g_repair.last ? g_repair.cursor : end;
    if (disp_put_long(sel, L"Start", to)) disp_put_long(sel, L"End", to);
  }
  if (sel) sel->Release();
  if (window) window->Release();
}
// Rohingya text that came in without Word's right-to-left mark (pasted as plain text, or typed before this version)
// is ordered like English, so the words of a line that also holds English swap places, and a comma or colon lands on
// the wrong side of its word. Each stretch of the paragraph that belongs to the Rohingya text (wordtext.h) and lacks
// the mark gets it, the way Word marks what an Arabic-script keyboard types. The cursor is put back where it was.
// What word_mark_rohingya_rtl has to do in one paragraph, worked out before anything is changed. Word ends an open
// undo step the moment a range's XML is read (measured 23 Dec 2026), so every read comes first and every change after.
struct MarkPlan { long start = 0; std::wstring text; std::vector<std::pair<size_t, size_t>> todo; };
// `all`: every stretch is taken without looking at the paragraph's XML (text pasted as plain text carries no marks;
// reading the XML would also end an Undo record that is being collected).
static MarkPlan word_plan_marks(IDispatch *range, bool rtl_paragraph, bool all = false) {
  MarkPlan plan;
  std::wstring xml, flat;
  std::vector<bool> marks;
  if (!range || !disp_get_str(range, L"Text", plan.text) || !disp_get_long(range, L"Start", plan.start)) return plan;
  const auto stretches = rtl_stretches(plan.text, rtl_paragraph);
  trace("plan", 1, (long)stretches.size(), (long)plan.text.size());
  if (stretches.empty()) return plan;
  if (all) { for (const auto &st : stretches) { if (plan.todo.size() >= 50) break; plan.todo.push_back(st); } return plan; }
  // One read of the whole paragraph's XML tells which characters carry the mark. (Only ever the whole paragraph:
  // see xml_text_marks.) Where the XML and the text cannot be matched character by character, the stretches are
  // marked only if some Rohingya text itself lacks the mark.
  if (!disp_get_str(range, L"WordOpenXML", xml)) return plan;
  const bool exact = xml_paragraph_marks(xml, plan.text, flat, marks);
  trace("plan", 4, (long)xml.size(), (long)flat.size());
  xml = xml_own_paragraph(xml);
  trace("plan", 2, exact, exact ? 0 : xml_lacks_rtl_mark(xml));
  if (!exact && !xml_lacks_rtl_mark(xml)) return plan;
  for (const auto &st : stretches) {
    if (plan.todo.size() >= 50) break;
    if (!exact || any_unmarked(marks, st.first, st.second)) plan.todo.push_back(st);
  }
  trace("plan", 3, (long)plan.todo.size(), rtl_paragraph);
  return plan;
}
// The font English takes at the cursor's place: the last one this keyboard met in this window, else the font of the
// paragraph's style, by its theme name where it has one.
static std::wstring word_english_font(IDispatch *sel) {
  std::wstring name = g_english.window && g_english.window == GetFocus() ? g_english.font : L"";
  if (!name.empty()) return name;
  IDispatch *style = disp_get(sel, L"Style");
  IDispatch *style_font = style ? disp_get(style, L"Font") : nullptr;
  if (style_font) disp_get_str(style_font, L"NameAscii", name);
  if (style_font) style_font->Release();
  if (style) style->Release();
  return is_fallback_font(name) ? L"" : name;
}
static void word_apply_marks(IDispatch *sel, IDispatch *range, IDispatch *app, IDispatch *&undo, bool &grouped, const MarkPlan &plan) {
  long sel_start = 0, sel_end = 0;
  if (plan.todo.empty() || !disp_get_long(sel, L"Start", sel_start) || !disp_get_long(sel, L"End", sel_end)) return;
  const long start = plan.start;
  const std::wstring &text = plan.text;
  bool moved = false;
  long marked_first = 0, marked_last = 0;
  const std::wstring ours = word_font();
  const std::wstring english = word_english_font(sel);
  for (const auto &st : plan.todo) {
    const size_t i = st.first, j = st.second;
    IDispatch *part = disp_get(range, L"Duplicate");
    std::wstring check;
    if (part && disp_put_long(part, L"Start", start + (long)i) && disp_put_long(part, L"End", start + (long)j) &&
        disp_get_str(part, L"Text", check) && check == text.substr(i, j - i)) {
      if (!undo && app && (undo = disp_get(app, L"UndoRecord"))) {
        VARIANT name; VariantInit(&name); name.vt = VT_BSTR; name.bstrVal = SysAllocString(L"Typing direction");
        grouped = SUCCEEDED(disp_call(undo, L"StartCustomRecord", DISPATCH_METHOD, nullptr, &name));
        VariantClear(&name);
      }
      if (disp_put_long(sel, L"Start", start + (long)i) && disp_put_long(sel, L"End", start + (long)j)) {
        const HRESULT marked = disp_call(sel, L"RtlRun", DISPATCH_METHOD, nullptr);
        trace("mark", (long)i, (long)j, marked);
        moved = true;
        marked_first = start + (long)i; marked_last = start + (long)j;
        // Marked text is drawn with its right-to-left font. Its own font places, which the keyboard filled so that
        // the letters could be typed, go back to the font of English: English typed beside the word later takes
        // that font and not the Rohingya one (measured 30 Dec 2026).
        // Word by word, and only the Rohingya letters: a space or sign between them keeps the Rohingya font, so
        // that the cursor behind it still has that font for the word typed next.
        for (size_t a = i; a < j && !english.empty() && english != ours;) {
          if (!is_rohingya_at(text, a)) { a++; continue; }
          size_t b = a;
          while (b < j && is_rohingya_at(text, b)) b += 2;
          IDispatch *word = disp_get(range, L"Duplicate");
          IDispatch *font = word && disp_put_long(word, L"Start", start + (long)a) && disp_put_long(word, L"End", start + (long)b)
                              ? disp_get(word, L"Font") : nullptr;
          std::wstring own;
          if (font && disp_get_str(font, L"NameAscii", own) && (own == ours || is_fallback_font(own))) {
            disp_put_str(font, L"NameAscii", english.c_str());
            disp_put_str(font, L"NameOther", english.c_str());
          } else if (font && own.empty()) {
            // Fonts differ inside the word (letters were added to a finished word): letter by letter.
            for (size_t c = a; c < b; c += 2) {
              IDispatch *one = disp_put_long(word, L"Start", start + (long)c) && disp_put_long(word, L"End", start + (long)c + 2)
                                 ? disp_get(word, L"Font") : nullptr;
              std::wstring has;
              if (one && disp_get_str(one, L"NameAscii", has) && (has == ours || is_fallback_font(has))) {
                disp_put_str(one, L"NameAscii", english.c_str());
                disp_put_str(one, L"NameOther", english.c_str());
              }
              if (one) one->Release();
            }
          }
          if (font) font->Release();
          if (word) word->Release();
          a = b;
        }
        // Word gives the mark to a space that follows the marked text as well. Where that space is not part of the
        // stretch it stays with the text around it, or it would show on the far side of the word.
        if (j < text.size() && (text[j] == L' ' || text[j] == 0x00A0) &&
            disp_put_long(sel, L"Start", start + (long)j) && disp_put_long(sel, L"End", start + (long)j + 1))
          disp_call(sel, L"LtrRun", DISPATCH_METHOD, nullptr);
      }
    }
    else trace("mark", (long)i, (long)j, -1);
    if (part) part->Release();
  }
  if (moved) {
    disp_put_long(sel, L"Start", sel_start); disp_put_long(sel, L"End", sel_end);
    word_note_repair(sel, start, start + (long)text.size(), sel_end, marked_first, marked_last);
  }
}
static void word_mark_rohingya_rtl(IDispatch *sel, IDispatch *range, IDispatch *app, IDispatch *&undo, bool &grouped) {
  if (!range) return;
  word_apply_marks(sel, range, app, undo, grouped, word_plan_marks(range, !word_paragraph_is_ltr(range)));
}
// The cursor stands between two characters of one word (letters, digits or Rohingya characters on both sides).
static bool word_caret_inside_word(IDispatch *sel) {
  IDispatch *para = word_caret_paragraph(sel);
  std::wstring text;
  long start = 0, at = 0;
  bool inside = false;
  if (para && disp_get_str(para, L"Text", text) && disp_get_long(para, L"Start", start) && disp_get_long(sel, L"Start", at)) {
    const long i = at - start;
    // The two joiners (U+200C, U+200D) stand inside words and count as part of them.
    auto in_word = [&](long k) { return k >= 0 && k < (long)text.size() && (iswalnum(text[k]) || (text[k] >= 0xD800 && text[k] <= 0xDFFF) || text[k] == 0x200C || text[k] == 0x200D); };
    inside = in_word(i - 1) && in_word(i);
  }
  if (para) para->Release();
  return inside;
}
// The cursor stands between two Rohingya characters.
static bool word_caret_inside_rohingya(IDispatch *sel) {
  IDispatch *para = word_caret_paragraph(sel);
  std::wstring text;
  long start = 0, at = 0;
  bool inside = false;
  if (para && disp_get_str(para, L"Text", text) && disp_get_long(para, L"Start", start) && disp_get_long(sel, L"Start", at)) {
    long before = at - start, after = at - start;                 // joiners beside the cursor are stepped over
    auto joiner = [&](long k) { return k >= 0 && k < (long)text.size() && (text[k] == 0x200C || text[k] == 0x200D); };
    while (joiner(before - 1)) before--;
    while (joiner(after)) after++;
    inside = before >= 2 && after < (long)text.size() && is_rohingya_at(text, (size_t)before - 2) && is_rohingya_at(text, (size_t)after);
  }
  if (para) para->Release();
  return inside;
}
// Which paragraph the cursor is in: the part of the document (main text, text box, header ...) and where the
// paragraph starts there. -1 when Word does not say.
static long long word_paragraph_id(IDispatch *sel, IDispatch *paragraph) {
  long story = 0, start = 0;
  if (!sel || !paragraph || !disp_get_long(sel, L"StoryType", story) || !disp_get_long(paragraph, L"Start", start)) return -1;
  return ((long long)story << 32) | (unsigned long)start;
}
// The line this keyboard last set up for Rohingya, and what it changed there.
static struct {
  HWND window = nullptr; long long paragraph = -1; bool turned = false;
  bool own_font_changed = false, font_changed = false;   // the line's own font, its right-to-left font
  std::wstring own_font_before, font_before;
} g_line;
// A Rohingya word typed into Word arrives without the right-to-left mark (see the note in word_set_direction). Once
// the word is finished (a space or a sign follows, or the keyboard is switched off) the Rohingya stretches of its
// paragraph that lack the mark get it, as one undo step of their own.
static HWND g_word_open = nullptr;   // the Word page in which a Rohingya letter was typed and its word is not yet finished
static void word_finish_typed(HWND h) {
  IDispatch *window = word_window(h);
  IDispatch *sel = word_selection(window);
  if (sel && word_is_caret(sel)) {
    IDispatch *app = disp_get(window, L"Application");
    IDispatch *undo = nullptr; bool grouped = false;
    IDispatch *range = word_caret_paragraph(sel);
    word_fix_rohingya_font(range, app, &undo, &grouped);
    word_mark_rohingya_rtl(sel, range, app, undo, grouped);
    if (range) range->Release();
    if (grouped) disp_call(undo, L"EndCustomRecord", DISPATCH_METHOD, nullptr);
    if (undo) undo->Release();
    if (app) app->Release();
  }
  if (sel) sel->Release();
  if (window) window->Release();
  g_word_open = nullptr;
}
static bool word_set_direction(HWND h, bool rtl) {
  IDispatch *window = word_window(h);
  if (!window) return false;
  bool done = false;
  IDispatch *sel = word_selection(window);
  if (sel && rtl) word_fix_fonts_near(window, sel);
  if (sel && !rtl && word_is_caret(sel) && !word_paragraph_is_empty(sel)) word_finish_typed(h);   // the word typed last
  if (!sel || !word_is_caret(sel)) {
  } else if (!word_paragraph_is_empty(sel)) {
    // A line that already has text keeps its direction. Rohingya in it is marked as right-to-left text; unmarked,
    // Word orders it like English and the words of a mixed line swap.
    if (rtl) {
      IDispatch *app = disp_get(window, L"Application");
      IDispatch *undo = nullptr; bool grouped = false;
      IDispatch *range = word_caret_paragraph(sel);
      word_mark_rohingya_rtl(sel, range, app, undo, grouped);
      std::wstring text;   // a style such as Heading 1 or Title turned a Rohingya-only line left-to-right
      if (range && word_paragraph_is_ltr(range) && disp_get_str(range, L"Text", text) && rohingya_only(text))
        disp_call(sel, L"RtlPara", DISPATCH_METHOD, nullptr);
      if (range) range->Release();
      if (grouped) disp_call(undo, L"EndCustomRecord", DISPATCH_METHOD, nullptr);
      if (undo) undo->Release();
      if (app) app->Release();
      // The letters typed next reach Word as typing. Word keeps the cursor's fonts for them only while the cursor is
      // not in the right-to-left state: from that state it falls back to the fonts of the text before the cursor,
      // which after English is a font without Rohingya letters (measured 30 Dec 2026). So the cursor is set
      // left-to-right with the Rohingya font in every font place, and the finished word gets its right-to-left mark
      // afterwards (word_finish_typed). The font English had is remembered and put back when the keyboard is
      // switched off (the branch below).
      // With the cursor inside a word Word applies a mark or a font to that whole word, not to the text typed next
      // (checked in Word, 23 Dec 2026): an English word is therefore left alone, and a Rohingya word, which is drawn
      // with its right-to-left font, takes the font in its own places without its mark being touched.
      const bool inside = word_caret_inside_word(sel);
      IDispatch *font = !inside || word_caret_inside_rohingya(sel) ? disp_get(sel, L"Font") : nullptr;
      std::wstring bi;
      IDispatch *para = word_caret_paragraph(sel);            // read before the cursor's fonts are set (see the key)
      const long long here = word_paragraph_id(sel, para);
      if (para) para->Release();
      trace("dir", 1, inside, trace_fonts(font));
      if (font && !inside) done = SUCCEEDED(disp_call(sel, L"LtrRun", DISPATCH_METHOD, nullptr));
      if (font && disp_get_str(font, L"NameBi", bi) && !font_has_rohingya(bi)) disp_put_str(font, L"NameBi", word_font().c_str());
      std::wstring english;
      if (font && word_own_font_for_typing(h, font, word_font(), english) && !inside) {
        if (g_line.window != h || g_line.paragraph != here) {
          g_line.window = h; g_line.paragraph = here;
          g_line.turned = false; g_line.font_changed = false; g_line.font_before.clear();
        }
        g_line.own_font_changed = true; g_line.own_font_before = english;
      }
      trace("dir", 2, done, trace_fonts(font));
      if (font) font->Release();
    } else {
      // Back to English in a line that has text: the English typed next takes the font the line had before this
      // keyboard set it up, or its style's font, not ours. Of the text already typed only the word typed last changes:
      // it gets its mark (word_finish_typed, above).
      IDispatch *font = word_caret_inside_word(sel) ? nullptr : disp_get(sel, L"Font");   // inside a word: that word would change
      IDispatch *para = word_caret_paragraph(sel);
      if (font) disp_call(sel, L"LtrRun", DISPATCH_METHOD, nullptr);   // the English typed next: not right-to-left text
      std::wstring now;
      if (font && disp_get_str(font, L"NameAscii", now) && (now == word_font() || is_fallback_font(now))) {
        const bool known = g_line.window == h && g_line.paragraph == word_paragraph_id(sel, para) && g_line.own_font_changed;
        std::wstring back = known ? g_line.own_font_before : L"";
        if (back.empty() && g_english.window == h) back = g_english.font;
        if (back.empty()) {
          IDispatch *style = disp_get(sel, L"Style");
          IDispatch *style_font = style ? disp_get(style, L"Font") : nullptr;
          if (style_font) disp_get_str(style_font, L"NameAscii", back);
          if (style_font) style_font->Release();
          if (style) style->Release();
        }
        if (!back.empty() && back != now) disp_put_str(font, L"Name", back.c_str());
      }
      if (para) para->Release();
      if (font) font->Release();
    }
  } else if (word_already_set(sel, rtl)) {
    // A new line after Enter takes the paragraph's direction but not always the right-to-left mark for the text typed
    // next; without it a later English word in the line swaps places with the Rohingya around it.
    // The new line can also have taken another font as its own (English was typed last on the line above); Word
    // draws with that font when it drops the mark, so our font is set there before the first letter is typed.
    if (rtl) {
      IDispatch *font = disp_get(sel, L"Font");
      IDispatch *para = word_caret_paragraph(sel);
      disp_call(sel, L"RtlRun", DISPATCH_METHOD, nullptr);
      trace("dir", 3, 0, trace_fonts(font));
      g_line.window = h; g_line.paragraph = word_paragraph_id(sel, para);
      g_line.turned = true;   // the line took its direction from the Rohingya line above, not from the person
      g_line.font_changed = false;
      g_line.own_font_changed = false;
      std::wstring bi;
      if (font && disp_get_str(font, L"NameBi", bi) && !font_has_rohingya(bi)) disp_put_str(font, L"NameBi", word_font().c_str());
      if (font && word_own_font_for_typing(h, font, word_font(), g_line.own_font_before)) g_line.own_font_changed = true;
      if (para) para->Release();
      if (font) font->Release();
    }
    done = true;
  }
  else {
    IDispatch *app = disp_get(window, L"Application");
    IDispatch *undo = app ? disp_get(app, L"UndoRecord") : nullptr;   // Word 2010 and later
    bool grouped = false;
    if (undo) {
      VARIANT name; VariantInit(&name); name.vt = VT_BSTR; name.bstrVal = SysAllocString(L"Typing direction");
      grouped = SUCCEEDED(disp_call(undo, L"StartCustomRecord", DISPATCH_METHOD, nullptr, &name));
      VariantClear(&name);
    }
    IDispatch *font = disp_get(sel, L"Font");
    IDispatch *para = word_caret_paragraph(sel);
    const std::wstring ours = word_font();
    const long long here = word_paragraph_id(sel, para);
    std::wstring bi;
    const bool has_bi = font && disp_get_str(font, L"NameBi", bi);
    if (rtl) {
      // An empty line starts from the right, in our font. What the line had before is remembered, so that switching
      // back on the still-empty line undoes exactly this and nothing else: size, bold and colour are the person's
      // and are never touched. Every font place of the cursor takes the Rohingya font; the font English had comes
      // back when the keyboard is switched off.
      g_line.window = h; g_line.paragraph = here;
      g_line.turned = word_paragraph_is_ltr(para);
      g_line.font_changed = g_line.own_font_changed = false;
      done = !g_line.turned || SUCCEEDED(disp_call(sel, L"RtlPara", DISPATCH_METHOD, nullptr));
      disp_call(sel, L"RtlRun", DISPATCH_METHOD, nullptr);   // the text typed next: right-to-left script
      if (has_bi && !font_has_rohingya(bi) && disp_put_str(font, L"NameBi", ours.c_str())) {
        g_line.font_changed = true; g_line.font_before = bi;
      }
      if (font && word_own_font_for_typing(h, font, ours, g_line.own_font_before)) g_line.own_font_changed = true;
      trace("dir", 4, done, trace_fonts(font));
    } else {
      // Back to English on a line that is still empty. A line this keyboard turned goes back to the left; so does a
      // new line after Rohingya text (it carries our right-to-left font). A line the person set right-to-left
      // themselves stays as they set it.
      const bool known = g_line.window == h && g_line.paragraph == here && here >= 0;
      const bool turn_back = known ? g_line.turned : (has_bi && bi == ours);
      done = !turn_back || SUCCEEDED(disp_call(sel, L"LtrPara", DISPATCH_METHOD, nullptr));
      // The right-to-left mark for the text typed next is taken off in every case: left on, Word would split
      // English signs and brackets typed next into right-to-left pieces (checked in Word, 23 Dec 2026).
      disp_call(sel, L"LtrRun", DISPATCH_METHOD, nullptr);
      // The line's own font goes back to what it was. Where that is not known (a new line after Rohingya text, a
      // line made by an earlier version) the font of the line's style is used, by its theme name ("+Body"), so the
      // text still follows the document's theme. Font.NameAscii is read, not Font.Name: while the right-to-left
      // mark is on, Font.Name shows the right-to-left font.
      std::wstring now;
      if (font && disp_get_str(font, L"NameAscii", now) && (now == ours || is_fallback_font(now))) {
        std::wstring back = known && g_line.own_font_changed ? g_line.own_font_before : L"";
        if (back.empty() && g_english.window == h) back = g_english.font;
        if (back.empty()) {
          IDispatch *style = disp_get(sel, L"Style");
          IDispatch *style_font = style ? disp_get(style, L"Font") : nullptr;
          if (style_font) disp_get_str(style_font, L"NameAscii", back);
          if (style_font) style_font->Release();
          if (style) style->Release();
        }
        if (!back.empty() && back != ours) disp_put_str(font, L"Name", back.c_str());
      }
      // Last, because setting the line's font can change the right-to-left font too.
      if (known && g_line.font_changed && !g_line.font_before.empty()) disp_put_str(font, L"NameBi", g_line.font_before.c_str());
      g_line.window = nullptr;
    }
    if (para) para->Release();
    if (font) font->Release();
    if (grouped) disp_call(undo, L"EndCustomRecord", DISPATCH_METHOD, nullptr);
    if (undo) undo->Release();
    if (app) app->Release();
  }
  if (sel) sel->Release();
  window->Release();
  return done;
}
// ---- Microsoft Word: room for tone marks stacked on one letter ----
// Word draws nothing above the top of a line on screen (print and PDF show everything), so with single spacing only
// the lowest of two or more tone marks on a letter is seen. Line spacing "At least" moves that top up; "Multiple" does
// not (both checked in Word 365, 23 Dec 2026). When a letter gets a second mark, its paragraph gets "At least" spacing
// just tall enough for the stack Spacing is only ever raised, never lowered; "Exactly"
// is the person's own fixed choice and is left alone. One Ctrl+Z takes the change back.
static bool disp_get_float(IDispatch *d, const wchar_t *name, float &out) {
  VARIANT v; VariantInit(&v);
  bool ok = SUCCEEDED(disp_call(d, name, DISPATCH_PROPERTYGET, &v)) && SUCCEEDED(VariantChangeType(&v, &v, 0, VT_R4));
  if (ok) out = v.fltVal;
  VariantClear(&v);
  return ok;
}
static bool disp_put_float(IDispatch *d, const wchar_t *name, float value) {
  if (!d) return false;
  DISPID id; LPOLESTR n = const_cast<LPOLESTR>(name);
  if (FAILED(d->GetIDsOfNames(IID_NULL, &n, 1, LOCALE_USER_DEFAULT, &id))) return false;
  VARIANT arg; VariantInit(&arg); arg.vt = VT_R4; arg.fltVal = value;
  DISPID put = DISPID_PROPERTYPUT;
  DISPPARAMS dp = {&arg, &put, 1, 1};
  return SUCCEEDED(d->Invoke(id, IID_NULL, LOCALE_USER_DEFAULT, DISPATCH_PROPERTYPUT, &dp, nullptr, nullptr, nullptr));
}
// The line height (points) that shows every stack of two or more marks in the range; 0 when there is none.
// `largest` is the largest text size among those stacks.
static float word_marks_need(IDispatch *range, float &largest) {
  std::wstring text;
  long start = 0;
  if (!range || !disp_get_str(range, L"Text", text) || !disp_get_long(range, L"Start", start)) return 0;
  float need = 0;
  int stacks = 0;
  largest = 0;
  for (size_t i = 0; i < text.size() && stacks < 200;) {
    if (!is_tone_mark_at(text, i)) { i++; continue; }
    size_t first = i; int count = 0;
    while (is_tone_mark_at(text, i)) { i += 2; count++; }
    if (count < 2) continue;
    stacks++;
    IDispatch *part = disp_get(range, L"Duplicate");
    IDispatch *font = nullptr;
    float size = 0;
    if (part && disp_put_long(part, L"Start", start + (long)first) && disp_put_long(part, L"End", start + (long)i) &&
        (font = disp_get(part, L"Font")) && disp_get_float(font, L"SizeBi", size) && size > 0 && size < 1700) {
      float h = (293 + stack_top(text, first, count)) * size / 1000.0f;
      if (h > need) need = h;
      if (size > largest) largest = size;
    }
    if (font) font->Release();
    if (part) part->Release();
  }
  return need > 0 ? ceilf(need * 2) / 2 : 0;   // to the next half point, as Word's spacing box counts
}
static void word_fit_marks(HWND h) {
  IDispatch *window = word_window(h);
  IDispatch *sel = word_selection(window);
  IDispatch *range = sel ? word_caret_paragraph(sel) : nullptr;
  IDispatch *pf = range ? disp_get(range, L"ParagraphFormat") : nullptr;
  IDispatch *font = range ? disp_get(range, L"Font") : nullptr;
  long rule = -1;
  float spacing = 0, size = 0;
  float largest = 0;
  float need = pf ? word_marks_need(range, largest) : 0;
  if (need > 0 && disp_get_long(pf, L"LineSpacingRule", rule) && disp_get_float(pf, L"LineSpacing", spacing)) {
    if (!font || !disp_get_float(font, L"SizeBi", size) || size <= 0 || size >= 1700) size = largest;   // mixed sizes: the largest stacked letter's
    // The height the paragraph has now (Windows' line height of the font is 1.395 times its size).
    float now = 0;
    switch (rule) {
      case 0: now = 1.395f * size; break;                    // single
      case 1: now = 1.5f * 1.395f * size; break;             // 1.5 lines
      case 2: now = 2.0f * 1.395f * size; break;             // double
      case 5: now = spacing / 12.0f * 1.395f * size; break;  // multiple: LineSpacing counts twelfths of a line
      case 3: now = spacing; break;                          // at least
      default: need = 0;                                     // exactly, or unknown: left alone
    }
    if (need > 0 && (rule != 3 || need > spacing)) {
      IDispatch *app = disp_get(window, L"Application");
      IDispatch *undo = app ? disp_get(app, L"UndoRecord") : nullptr;
      bool grouped = false;
      if (undo) {
        VARIANT name; VariantInit(&name); name.vt = VT_BSTR; name.bstrVal = SysAllocString(L"Room for tone marks");
        grouped = SUCCEEDED(disp_call(undo, L"StartCustomRecord", DISPATCH_METHOD, nullptr, &name));
        VariantClear(&name);
      }
      if (disp_put_long(pf, L"LineSpacingRule", 3)) disp_put_float(pf, L"LineSpacing", need > now ? need : ceilf(now * 2) / 2);
      if (grouped) disp_call(undo, L"EndCustomRecord", DISPATCH_METHOD, nullptr);
      if (undo) undo->Release();
      if (app) app->Release();
    }
  }
  if (font) font->Release();
  if (pf) pf->Release();
  if (range) range->Release();
  if (sel) sel->Release();
  if (window) window->Release();
}
// The letter just typed: Word sometimes gives it its fallback font although the paragraph has ours (seen in a text
// box, header and footer, 23 Dec 2026), so the paragraph at the cursor is given our font again where needed.
static void word_fix_caret_font(HWND h) {
  IDispatch *window = word_window(h);
  IDispatch *sel = word_selection(window);
  IDispatch *font = sel ? disp_get(sel, L"Font") : nullptr;
  std::wstring bi;
  if (font && disp_get_str(font, L"NameBi", bi) && !font_has_rohingya(bi)) {
    IDispatch *app = disp_get(window, L"Application");
    IDispatch *range = word_caret_paragraph(sel);
    word_fix_rohingya_font(range, app);
    if (range) range->Release();
    if (app) app->Release();
  }
  if (font) font->Release();
  if (sel) sel->Release();
  if (window) window->Release();
}
// A sign, digit or space typed in a right-to-left paragraph without Word's right-to-left mark is placed like English:
// a colon at the end of a Rohingya line shows at its right edge, before the first word (seen 23 Dec 2026).
// Without the mark 33 of 39 line endings tested land on the wrong side; with it 18 of 18 are right. Word marks what
// an Arabic-script keyboard types the same way. The `count` characters before the cursor get the mark if they lack it.
static void word_mark_sign(HWND h, size_t count) {
  IDispatch *window = word_window(h);
  IDispatch *sel = word_selection(window);
  long at = 0;
  if (sel && word_is_caret(sel) && disp_get_long(sel, L"Start", at) && at >= (long)count) {
    IDispatch *range = disp_get(sel, L"Range");
    IDispatch *para = word_caret_paragraph(sel);
    std::wstring xml;
    // The marks are read from the XML of the whole paragraph, never of the few characters alone (xml_text_marks).
    std::wstring text, flat;
    std::vector<bool> marks;
    long para_start = 0;
    if (range && para && !word_paragraph_is_ltr(para) && disp_get_long(para, L"Start", para_start) && at - (long)count >= para_start &&
        disp_get_str(para, L"Text", text) && disp_get_str(para, L"WordOpenXML", xml) &&
        xml_paragraph_marks(xml, text, flat, marks) &&
        any_unmarked(marks, (size_t)(at - (long)count - para_start), (size_t)(at - para_start)) &&
        disp_put_long(sel, L"Start", at - (long)count)) {
      IDispatch *app = disp_get(window, L"Application");
      IDispatch *undo = app ? disp_get(app, L"UndoRecord") : nullptr;
      bool grouped = false;
      if (undo) {
        VARIANT name; VariantInit(&name); name.vt = VT_BSTR; name.bstrVal = SysAllocString(L"Typing direction");
        grouped = SUCCEEDED(disp_call(undo, L"StartCustomRecord", DISPATCH_METHOD, nullptr, &name));
        VariantClear(&name);
      }
      disp_call(sel, L"RtlRun", DISPATCH_METHOD, nullptr);
      VARIANT end; VariantInit(&end); end.vt = VT_I4; end.lVal = 0;   // wdCollapseEnd: the cursor where it was
      disp_call(sel, L"Collapse", DISPATCH_METHOD, nullptr, &end);
      word_note_repair(sel, at - (long)count, at, at, at - (long)count, at);
      if (grouped) disp_call(undo, L"EndCustomRecord", DISPATCH_METHOD, nullptr);
      if (undo) undo->Release();
      if (app) app->Release();
    }
    if (para) para->Release();
    if (range) range->Release();
  }
  if (sel) sel->Release();
  if (window) window->Release();
}
// In a text box Word does not keep the right-to-left mark on letters as they are typed, even when it is set before
// each one; marking the finished word does hold (real typing, 23 Dec 2026). So outside the main text (text box,
// header, footer, note) the whole line is looked at when a space or sign ends a word, and every stretch of Rohingya
// that lacks the mark gets it. Returns true when the line was handled here.
static bool word_mark_boxed_line(HWND h) {
  IDispatch *window = word_window(h);
  IDispatch *sel = word_selection(window);
  long story = 1;
  const bool boxed = sel && word_is_caret(sel) && disp_get_long(sel, L"StoryType", story) && story != 1;
  if (boxed) {
    IDispatch *app = disp_get(window, L"Application");
    IDispatch *undo = nullptr; bool grouped = false;
    IDispatch *range = word_caret_paragraph(sel);
    word_mark_rohingya_rtl(sel, range, app, undo, grouped);
    if (grouped) disp_call(undo, L"EndCustomRecord", DISPATCH_METHOD, nullptr);
    if (undo) undo->Release();
    if (range) range->Release();
    if (app) app->Release();
  }
  if (sel) sel->Release();
  if (window) window->Release();
  return boxed;
}
// Run just after the key's edit session has finished, when Word allows its object model to be used again.
static struct { HWND target = nullptr; bool marks = false; size_t sign = 0; bool word_end = false; UINT_PTR timer = 0; } g_after;
// Recording only: whether Word is collecting changes into one named Undo step at this point (1 before a key is
// typed, 2 after it, 3 after the look at the font and marks that follows a key).
static void trace_undo(HWND h, long point) {
  if (!trace_on() || !is_word_document(h)) return;
  long open = -1;
  if (IDispatch *window = word_window(h)) {
    if (IDispatch *app = disp_get(window, L"Application")) {
      if (IDispatch *undo = disp_get(app, L"UndoRecord")) {
        VARIANT v; VariantInit(&v);
        if (SUCCEEDED(disp_call(undo, L"IsRecordingCustomRecord", DISPATCH_PROPERTYGET, &v)) && v.vt == VT_BOOL) open = v.boolVal ? 1 : 0;
        VariantClear(&v);
        undo->Release();
      }
      app->Release();
    }
    window->Release();
  }
  trace("undo", point, open, 0);
}
// ---- Plain text boxes: a font that has the Rohingya letters ----
// A standard Windows text box (the Run box, a file being renamed, boxes in older programs) draws with the one font
// its program gave it, usually Segoe UI, and Windows does not borrow a font with Rohingya letters for it: the letters
// show as empty squares. The same box with RLI Sans draws them joined and from the right (measured 23 Dec 2026). So
// when a Rohingya letter is typed into such a box, the box is given RLI Sans in the same size and weight; when the
// keyboard is switched off and no Rohingya is left in the box, it gets its own font back. A box whose font already
// has the letters, a password box, or a box holding characters RLI Sans does not have is left alone.
// Setting: HKCU\Software\Rohingya Language Institute\RLI Rohingya Phonetic, BoxFont (DWORD), 0 = off. Default on.
static bool box_font_on() {
  DWORD v = 1, sz = sizeof v;
  if (RegGetValueW(HKEY_CURRENT_USER, CONFIG_KEY, L"BoxFont", RRF_RT_REG_DWORD, nullptr, &v, &sz) != ERROR_SUCCESS) return true;
  return v != 0;
}
struct BoxFont { HWND box; HFONT before; HFONT ours; };
// The plain Windows text box, also as a .NET program wraps it (class "WindowsForms10.EDIT.app..."): the same box,
// drawn with the font it is given (measured 1 Jan 2027: without RLI Sans it shows empty squares there too).
static bool is_standard_edit(HWND h) { return is_classic_edit(h); }
// False when the box holds more text than is looked through: such a box is left exactly as it is.
static bool box_text(HWND h, std::wstring &t) {
  t.clear();
  const int n = GetWindowTextLengthW(h);
  if (n > 4096) return false;
  if (n <= 0) return true;
  t.assign(n + 1, L'\0');
  t.resize(GetWindowTextW(h, &t[0], n + 1));
  return true;
}
static bool has_rohingya(const std::wstring &t) {
  for (size_t i = 0; i + 1 < t.size(); i++)
    if (t[i] == 0xD803 && t[i + 1] >= 0xDD00 && t[i + 1] <= 0xDD3F) return true;
  return false;
}
// Can this font show every character of the text? Rohingya letters count as shown (the caller picked the font for them).
static bool font_shows(HFONT font, const std::wstring &t) {
  HDC dc = CreateCompatibleDC(nullptr);
  if (!dc) return false;
  HGDIOBJ old = SelectObject(dc, font);
  bool all = true;
  for (size_t i = 0; i < t.size() && all; i++) {
    const WCHAR c = t[i];
    if (c == L'\r' || c == L'\n' || c == L'\t') continue;
    if (c == 0x200E || c == 0x200F || (c >= 0x202A && c <= 0x202E) || (c >= 0x2066 && c <= 0x2069)) continue;   // direction marks: never drawn
    if (c >= 0xD800 && c <= 0xDBFF) {
      all = c == 0xD803 && i + 1 < t.size() && t[i + 1] >= 0xDD00 && t[i + 1] <= 0xDD3F;
      i++;
      continue;
    }
    WORD glyph = 0xFFFF;
    all = GetGlyphIndicesW(dc, &c, 1, &glyph, GGI_MARK_NONEXISTING_GLYPHS) == 1 && glyph != 0xFFFF;
  }
  SelectObject(dc, old);
  DeleteDC(dc);
  return all;
}
// Formatted RichEdit boxes of the current kind (RICHEDIT50W: WordPad, many programs' message and note boxes) pick a
// font for each writing themselves and give Rohingya letters one without them (Calibri, measured 1 Jan 2027). The box
// has a documented request for this, its font association (EM_SETCHARFORMAT with SCF_ASSOCIATEFONT): with RLI Sans
// associated the box draws Rohingya letters with RLI Sans and leaves English and 16 other writings in the fonts they
// had (measured on Windows Server 2025 and Windows 11 Arm). Nothing in the text is changed. Only this kind of box is
// asked: the older kind (RichEdit20W) takes the same request as a font for all its text, and plain-text boxes ignore it.
// The current kind of RichEdit box: class "RICHEDIT50W", or "WindowsForms10.RichEdit50W.app..." in a .NET program.
static bool is_rich50(HWND h) {
  WCHAR c[96] = {};
  if (!h || !GetClassNameW(h, c, 95)) return false;
  return _wcsicmp(c, L"RICHEDIT50W") == 0 || _wcsnicmp(c, L"WindowsForms10.RichEdit50W.", 27) == 0;
}
static void rich_font_for_rohingya(HWND h) {
  if (!is_rich50(h)) return;
  if (GetWindowThreadProcessId(h, nullptr) != GetCurrentThreadId()) return;
  if ((GetWindowLongPtrW(h, GWL_STYLE) & ES_PASSWORD) || (SendMessageW(h, EM_GETTEXTMODE, 0, 0) & TM_PLAINTEXT)) return;
  static std::vector<HWND> asked;                       // this thread's boxes that have the association
  for (size_t i = asked.size(); i-- > 0;) {
    if (asked[i] == h) return;
    if (!IsWindow(asked[i])) asked.erase(asked.begin() + i);
  }
  if (!font_has_rohingya(L"RLI Sans")) return;          // ours is not installed
  CHARFORMAT2W f = {};
  f.cbSize = sizeof f;
  f.dwMask = CFM_FACE | CFM_CHARSET | CFM_LCID;
  f.bCharSet = DEFAULT_CHARSET;
  wcscpy(f.szFaceName, L"RLI Sans");
  if (SendMessageW(h, EM_SETCHARFORMAT, SCF_ASSOCIATEFONT, (LPARAM)&f)) asked.push_back(h);
}
// The older kind of formatted box (RichEdit20W, also "WindowsForms10.RichEdit20W.app..." in a .NET program) has no
// font association: it draws Rohingya letters with the font at the cursor and shows empty squares when that font lacks
// them (measured 1 Jan 2027). There the font at the cursor is set to RLI Sans for the letters about to be typed, the
// way a person would pick a font before typing; when the keyboard is switched off the cursor gets its font back.
struct Rich20Font { HWND box; WCHAR face[LF_FACESIZE]; BYTE charset; BYTE pitch; };
static thread_local std::vector<Rich20Font> t_rich20;
static bool is_rich20(HWND h) {
  WCHAR c[96] = {};
  if (!h || !GetClassNameW(h, c, 95)) return false;
  return _wcsicmp(c, L"RichEdit20W") == 0 || _wcsnicmp(c, L"WindowsForms10.RichEdit20W.", 27) == 0;
}
static void rich20_font_for_rohingya(HWND h) {
  if (!is_rich20(h) || GetWindowThreadProcessId(h, nullptr) != GetCurrentThreadId()) return;
  if ((GetWindowLongPtrW(h, GWL_STYLE) & (ES_PASSWORD | ES_READONLY)) || (SendMessageW(h, EM_GETTEXTMODE, 0, 0) & TM_PLAINTEXT)) return;
  CHARFORMAT2W now = {};
  now.cbSize = sizeof now;
  SendMessageW(h, EM_GETCHARFORMAT, SCF_SELECTION, (LPARAM)&now);
  if ((now.dwMask & CFM_FACE) && (_wcsicmp(now.szFaceName, L"RLI Sans") == 0 || font_has_rohingya(now.szFaceName))) return;
  if (!font_has_rohingya(L"RLI Sans")) return;          // ours is not installed
  for (size_t i = t_rich20.size(); i-- > 0;)
    if (t_rich20[i].box == h || !IsWindow(t_rich20[i].box)) t_rich20.erase(t_rich20.begin() + i);
  if (now.dwMask & CFM_FACE) {
    Rich20Font keep = {};
    keep.box = h; wcsncpy(keep.face, now.szFaceName, LF_FACESIZE - 1); keep.charset = now.bCharSet; keep.pitch = now.bPitchAndFamily;
    t_rich20.push_back(keep);
  }
  CHARFORMAT2W f = {};
  f.cbSize = sizeof f;
  f.dwMask = CFM_FACE | CFM_CHARSET;
  f.bCharSet = DEFAULT_CHARSET;
  wcscpy(f.szFaceName, L"RLI Sans");
  const LRESULT done = SendMessageW(h, EM_SETCHARFORMAT, SCF_SELECTION, (LPARAM)&f);
  trace("rich20", (long)done, 0, 0);
}
// Called when the keyboard is switched off: the cursor of such a box gets the font it had, for what is typed next.
static void rich20_fonts_back() {
  for (size_t i = t_rich20.size(); i-- > 0;) {
    const Rich20Font b = t_rich20[i];
    if (!IsWindow(b.box) || GetWindowThreadProcessId(b.box, nullptr) != GetCurrentThreadId()) continue;
    CHARRANGE at = {};
    SendMessageW(b.box, EM_EXGETSEL, 0, (LPARAM)&at);
    CHARFORMAT2W now = {};
    now.cbSize = sizeof now;
    SendMessageW(b.box, EM_GETCHARFORMAT, SCF_SELECTION, (LPARAM)&now);
    if (at.cpMin != at.cpMax || !(now.dwMask & CFM_FACE) || _wcsicmp(now.szFaceName, L"RLI Sans") != 0) continue;   // text selected, or another font by now
    CHARFORMAT2W f = {};
    f.cbSize = sizeof f;
    f.dwMask = CFM_FACE | CFM_CHARSET;
    f.bCharSet = b.charset; f.bPitchAndFamily = b.pitch;
    wcsncpy(f.szFaceName, b.face, LF_FACESIZE - 1);
    SendMessageW(b.box, EM_SETCHARFORMAT, SCF_SELECTION, (LPARAM)&f);
  }
  t_rich20.clear();
}
// Called before a Rohingya letter goes into the focused window.
static void box_font_for_rohingya(std::vector<BoxFont> &boxes, HWND h) {
  if (box_font_on()) { rich_font_for_rohingya(h); rich20_font_for_rohingya(h); }
  if (!is_standard_edit(h) || (GetWindowLongPtrW(h, GWL_STYLE) & ES_PASSWORD) || !box_font_on()) return;
  HFONT now = (HFONT)SendMessageW(h, WM_GETFONT, 0, 0);
  for (const BoxFont &b : boxes) if (b.box == h && b.ours == now) return;      // already done
  LOGFONTW lf = {};
  if (!GetObjectW(now ? now : (HFONT)GetStockObject(SYSTEM_FONT), sizeof lf, &lf)) return;   // no font set: the system font
  if (font_has_rohingya(lf.lfFaceName)) return;            // the program's own font shows the letters
  if (!font_has_rohingya(L"RLI Sans")) return;             // ours is not installed: Windows would give some other font
  std::wstring text;
  if (!box_text(h, text)) return;
  wcsncpy(lf.lfFaceName, L"RLI Sans", LF_FACESIZE - 1);
  lf.lfFaceName[LF_FACESIZE - 1] = 0;
  lf.lfCharSet = DEFAULT_CHARSET;
  HFONT ours = CreateFontIndirectW(&lf);
  if (!ours) return;
  if (!font_shows(ours, text)) { DeleteObject(ours); return; }    // the box holds letters RLI Sans lacks
  for (size_t i = boxes.size(); i-- > 0;)            // an earlier entry for this window, or for one long gone
    if (boxes[i].box == h || !IsWindow(boxes[i].box)) { DeleteObject(boxes[i].ours); boxes.erase(boxes.begin() + i); }
  boxes.push_back({h, now, ours});
  SendMessageW(h, WM_SETFONT, (WPARAM)ours, TRUE);
}
// Called when the keyboard is switched off: boxes with no Rohingya left get their own font back.
static void box_fonts_back(std::vector<BoxFont> &boxes) {
  for (size_t i = boxes.size(); i-- > 0;) {
    const BoxFont b = boxes[i];
    if (IsWindow(b.box)) {
      std::wstring text;
      if ((HFONT)SendMessageW(b.box, WM_GETFONT, 0, 0) != b.ours) {}          // the program has set a font of its own since
      else if (!box_text(b.box, text) || has_rohingya(text)) continue;         // still needed
      else SendMessageW(b.box, WM_SETFONT, (WPARAM)(b.before && GetObjectType(b.before) == OBJ_FONT ? b.before : nullptr), TRUE);
    }
    DeleteObject(b.ours);
    boxes.erase(boxes.begin() + i);
  }
}
// Recording only: what Excel itself says about the cell being edited. Excel's own programming interface (XLCALL32.DLL
// in Excel's folder, declared in Microsoft's Excel SDK header XLCALL.H) has a call for it; a text service runs on
// Excel's main thread, where that call is allowed. Notes the result, the mode (1 enter, 2 edit), the length of the
// text, the selection and the cursor: numbers only.
static void trace_excel_cell(long point) {
  if (!trace_on()) return;
  WCHAR cls[16] = {};       // only from the window of a sheet or its formula bar: that is Excel's main thread
  if (!GetClassNameW(GetFocus(), cls, 15) || wcsncmp(cls, L"EXCEL", 5) != 0) return;
  struct CellText { int mode; int length; char *text; int first, last, caret; };
  typedef long (__stdcall *CellCall)(int, void *);
  static CellCall call = nullptr;
  static bool looked = false;
  if (!looked) {
    looked = true;
    WCHAR path[MAX_PATH] = {};
    DWORD n = GetModuleFileNameW(nullptr, path, MAX_PATH);
    if (!n || n >= MAX_PATH) return;
    std::wstring exe(path);
    size_t cut = exe.find_last_of(L'\\');
    if (cut == std::wstring::npos || _wcsicmp(exe.c_str() + cut + 1, L"EXCEL.EXE") != 0) return;
    HMODULE lib = GetModuleHandleW(L"XLCALL32.DLL");
    if (!lib) lib = LoadLibraryExW((exe.substr(0, cut + 1) + L"XLCALL32.DLL").c_str(), nullptr, LOAD_WITH_ALTERED_SEARCH_PATH);
    if (lib) call = (CellCall)(void *)GetProcAddress(lib, "LPenHelper");
    trace("cell-call", lib != nullptr, call != nullptr, 0);
  }
  if (!call) return;
  CellText info = {};
  long result = call(14 | 0x4000, &info);      // xlGetFmlaInfo
  const bool open = result == 0 && info.mode != 0;   // with no cell being edited the rest is not filled in
  trace("cell", point * 10 + (result == 0 ? info.mode : 9), open ? info.length : -1, open ? info.caret : -1);
  if (open) trace("cell-sel", info.first, info.last, info.text != nullptr);
}
// A sign or digit typed into Word is handed over as typing, and Word paints it at once: in a right-to-left line it
// stood for one picture on the wrong side, until the look after the key gave it the mark ("91." before "19.", frames
// of 1 Jan 2027; a look that merely came sooner changed nothing). So three messages go to Word's queue in order:
// one to a window of our own that stops Word's redrawing when the cursor stands in a right-to-left paragraph, the
// typing itself, and one that does the look after the key and lets Word redraw again. A timer lets Word redraw in
// any case a moment later, so that its page can never stay still.
static const UINT AFTER_LOOK = WM_APP + 2, AFTER_HIDE = WM_APP + 3;
static thread_local HWND g_after_port = nullptr;
static thread_local struct { IDispatch *app = nullptr; UINT_PTR timer = 0; int tries = 0; } g_after_hidden;
static bool word_redraw(IDispatch *app, bool on);
static bool word_redraws(IDispatch *app);
static void CALLBACK word_show_timer(HWND, UINT, UINT_PTR, DWORD);
static void word_show_again() {
  if (!g_after_hidden.app) return;
  if (word_redraw(g_after_hidden.app, true) || ++g_after_hidden.tries >= 40) {
    trace("sign-shown", g_after_hidden.tries, 0, 0);
    g_after_hidden.app->Release(); g_after_hidden.app = nullptr; g_after_hidden.tries = 0;
    if (g_after_hidden.timer) { KillTimer(nullptr, g_after_hidden.timer); g_after_hidden.timer = 0; InterlockedDecrement(&g_refs); }
  }
}
static void CALLBACK word_show_timer(HWND, UINT, UINT_PTR, DWORD) { word_show_again(); }
static void word_hide_sign(HWND h) {
  if (g_after_hidden.app || !auto_direction_on()) return;
  IDispatch *window = word_window(h);
  IDispatch *sel = word_selection(window);
  IDispatch *para = sel && word_is_caret(sel) ? word_caret_paragraph(sel) : nullptr;
  IDispatch *app = para && !word_paragraph_is_ltr(para) ? disp_get(window, L"Application") : nullptr;
  if (app && word_redraws(app) && word_redraw(app, false)) {
    g_after_hidden.app = app; app = nullptr; g_after_hidden.tries = 0;
    if ((g_after_hidden.timer = SetTimer(nullptr, 0, 150, word_show_timer)) != 0) InterlockedIncrement(&g_refs);
    else word_show_again();                                 // no timer to fall back on: nothing is hidden
  }
  if (app) app->Release();
  if (para) para->Release();
  if (sel) sel->Release();
  if (window) window->Release();
}
static LRESULT CALLBACK after_port(HWND h, UINT message, WPARAM w, LPARAM l);
static HWND after_port_window() {
  if (!g_after_port) {
    g_after_port = CreateWindowExW(0, L"Static", nullptr, 0, 0, 0, 0, 0, HWND_MESSAGE, nullptr, nullptr, nullptr);
    if (g_after_port) SetWindowLongPtrW(g_after_port, GWLP_WNDPROC, (LONG_PTR)after_port);
  }
  return g_after_port;
}
static void word_hide_sign_ask(HWND h) { if (HWND port = after_port_window()) PostMessageW(port, AFTER_HIDE, (WPARAM)h, 0); }
static void CALLBACK after_key_timer(HWND, UINT, UINT_PTR id, DWORD) {
  if (g_keys_waiting > 0) return;   // a letter is still on its way: its cursor is left alone, the timer comes again
  KillTimer(nullptr, id); g_after.timer = 0;
  if (g_after.target && GetFocus() == g_after.target) {
    trace("after", g_after.word_end, (long)g_after.sign, g_after.marks);
    if (g_after.word_end && auto_direction_on()) word_finish_typed(g_after.target);
    if (g_after.sign && auto_direction_on() && !word_mark_boxed_line(g_after.target)) word_mark_sign(g_after.target, g_after.sign);
    word_fix_caret_font(g_after.target);
    if (g_after.marks) word_fit_marks(g_after.target);
    trace_undo(g_after.target, 3);
  }
  g_after.target = nullptr; g_after.marks = false; g_after.sign = 0; g_after.word_end = false;
  word_show_again();
  InterlockedDecrement(&g_refs);
}
static LRESULT CALLBACK after_port(HWND h, UINT message, WPARAM w, LPARAM l) {
  if (message == AFTER_HIDE) { if (GetFocus() == (HWND)w) word_hide_sign((HWND)w); return 0; }
  if (message == AFTER_LOOK) { if (g_after.timer) after_key_timer(nullptr, 0, g_after.timer, 0); return 0; }
  return DefWindowProcW(h, message, w, l);
}
static void word_after_key(HWND h, bool marks, size_t sign_len, bool word_end) {
  if (!is_word_document(h)) return;
  if (g_after.target != h) { g_after.marks = false; g_after.sign = 0; g_after.word_end = false; }
  g_after.target = h; g_after.marks = g_after.marks || marks;
  if (!word_end && !sign_len) g_word_open = h;
  g_after.word_end = g_after.word_end || word_end;
  g_after.sign = sign_len ? g_after.sign + sign_len : 0;   // signs typed one after another are checked together
  if (!g_after.timer && (g_after.timer = SetTimer(nullptr, 0, 0, after_key_timer)) != 0) {
    InterlockedIncrement(&g_refs);
    if (HWND port = after_port_window()) PostMessageW(port, AFTER_LOOK, 0, 0);
  }
}
// Ctrl+V in Word: text pasted as plain text arrives without Word's right-to-left mark and in Word's fallback font, so
// its words show in the wrong order. A style chosen from the keyboard (Ctrl+Alt+1 ... for headings) turns a Rohingya
// line left-to-right and takes its font. Word does the same to Arabic text (compared 23 Dec 2026). Every paragraph the
// command touched is checked once, as soon as Word has finished it, as one undo step of its own. Only Rohingya text is
// changed: stretches that lack the mark get it, a line with nothing but Rohingya starts from the right, and Rohingya
// in a font without Rohingya letters gets ours.
static struct { HWND target = nullptr; UINT_PTR timer = 0; long story = -1; long start = -1; } g_command;
static bool word_lock_only();          // another keyboard is on in Word: only fonts and pasted lines are looked after
// A check nobody asked for with a key (see the watch below) must not fight the person: if they take its change back
// with Undo, the line is exactly as the check first met it, and it is then left alone. Each such check remembers the
// lines it looked at (where, which style, which text); a line met again unchanged is passed over.
struct SeenLine {
  long story, start; std::wstring style; size_t text;
  bool operator==(const SeenLine &o) const { return story == o.story && start == o.start && text == o.text && style == o.style; }
};
static std::vector<SeenLine> g_seen_lines;
static int g_seen_steps = 0;   // steps back by key since the lines were remembered
// `record`: an Undo record the caller has already opened; the changes join it and it is closed here.
// `plain`: the lines were pasted as plain text (see word_plan_marks).
static void word_check_lines(HWND h, long story_before, long start_before, bool unasked = false, bool plain = false,
                             IDispatch *record = nullptr) {
  IDispatch *window = word_window(h);
  IDispatch *sel = word_selection(window);
  long story = 0, at = 0;
  if (sel && disp_get_long(sel, L"StoryType", story) && disp_get_long(sel, L"Start", at)) {
    IDispatch *app = disp_get(window, L"Application");
    IDispatch *undo = record; bool grouped = record != nullptr;
    if (record) record->AddRef();
    // From where the cursor was before the command to where it is now (a paste); else the paragraphs the cursor or
    // the selection is in (a style).
    IDispatch *span = disp_get(sel, L"Range");
    if (span && word_is_caret(sel) && story == story_before && start_before >= 0 && start_before < at) disp_put_long(span, L"Start", start_before);
    IDispatch *paras = span ? disp_get(span, L"Paragraphs") : nullptr;
    long count = 0;
    if (paras) disp_get_long(paras, L"Count", count);
    std::vector<SeenLine> seen;
    bool taken_back = false;   // a remembered line is back as it was: its change was undone with the Undo button
    // First every paragraph is read, then every change is made, so that all of it is one undo step (see MarkPlan).
    struct Work { IDispatch *range; IDispatch *pf; bool turn; MarkPlan marks; };
    std::vector<Work> work;
    long turned = 0;
    for (long n = 1; n <= count && n <= 60; n++) {   // a very long paste: the rest is checked where typing goes on
      VARIANT index; VariantInit(&index); index.vt = VT_I4; index.lVal = n;
      IDispatch *para = disp_get(paras, L"Item", &index);
      IDispatch *range = para ? disp_get(para, L"Range") : nullptr;
      if (para) para->Release();
      if (!range) continue;
      std::wstring text;
      if (unasked) {
        SeenLine line{story, 0, {}, 0};
        disp_get_long(range, L"Start", line.start);
        if (IDispatch *style = disp_get(range, L"Style")) { disp_get_str(style, L"NameLocal", line.style); style->Release(); }
        if (disp_get_str(range, L"Text", text)) line.text = std::hash<std::wstring>()(text);
        const bool met = std::find(g_seen_lines.begin(), g_seen_lines.end(), line) != g_seen_lines.end();
        seen.push_back(std::move(line));
        if (met) { taken_back = true; range->Release(); continue; }
      }
      IDispatch *pf = disp_get(range, L"ParagraphFormat");
      const bool ltr = word_paragraph_is_ltr(range);
      const bool turn = pf && ltr && disp_get_str(range, L"Text", text) && rohingya_only(text);
      work.push_back({range, pf, turn, word_plan_marks(range, !ltr || turn, plain)});
    }
    for (Work &w : work) {
      if (w.turn) {
        turned++;
        if (!undo && app && (undo = disp_get(app, L"UndoRecord"))) {
          VARIANT name; VariantInit(&name); name.vt = VT_BSTR; name.bstrVal = SysAllocString(L"Typing direction");
          grouped = SUCCEEDED(disp_call(undo, L"StartCustomRecord", DISPATCH_METHOD, nullptr, &name));
          VariantClear(&name);
        }
        disp_put_long(w.pf, L"ReadingOrder", 0);   // wdReadingOrderRtl
      }
      word_apply_marks(sel, w.range, app, undo, grouped, w.marks);
      word_fix_rohingya_font(w.range, app, &undo, &grouped);
      if (w.pf) w.pf->Release();
      w.range->Release();
    }
    if (grouped) disp_call(undo, L"EndCustomRecord", DISPATCH_METHOD, nullptr);
    trace("check", unasked, count, turned);
    if (unasked) { g_seen_lines.swap(seen); g_seen_steps = taken_back ? 1 : 0; }
    if (undo) undo->Release();
    if (paras) paras->Release();
    if (span) span->Release();
    if (app) app->Release();
  }
  if (sel) sel->Release();
  if (window) window->Release();
}
// Comments and replies: Word shows a posted comment left-to-right and lets nothing be done while it is still being
// written (it is not in the document until it is posted). A posted comment whose first letter is Rohingya is written
// back once as right-to-left text, each Rohingya stretch marked, with nothing selected and the cursor left alone.
// Comments holding anything but plain text (a mention, a picture) are left as they are.
// `only_new`: nothing is read unless the number of comments has changed since the last look (a cheap first test).
static void word_check_comments(HWND h, bool only_new = false) {
  static HWND seen_in = nullptr; static long seen = -1;
  IDispatch *window = word_window(h);
  IDispatch *doc = window ? disp_get(window, L"Document") : nullptr;
  IDispatch *comments = doc ? disp_get(doc, L"Comments") : nullptr;
  long count = 0;
  if (comments) disp_get_long(comments, L"Count", count);
  if (only_new && seen_in == h && seen == count) count = 0;
  else { seen_in = h; seen = count; }
  const std::wstring font = word_font();
  for (long n = count; n >= 1 && n > count - 300; n--) {
    VARIANT index; VariantInit(&index); index.vt = VT_I4; index.lVal = n;
    IDispatch *comment = disp_get(comments, L"Item", &index);
    IDispatch *range = comment ? disp_get(comment, L"Range") : nullptr;
    IDispatch *paras = range ? disp_get(range, L"Paragraphs") : nullptr;
    VARIANT one; VariantInit(&one); one.vt = VT_I4; one.lVal = 1;
    IDispatch *first = paras ? disp_get(paras, L"Item", &one) : nullptr;
    long order = -1; std::wstring text;
    if (first && disp_get_long(first, L"ReadingOrder", order) && order == 1 &&      // wdReadingOrderLtr
        disp_get_str(range, L"Text", text) && wordtext::is_plain_text(text) &&
        wordtext::starts_with_rohingya(text.substr(0, text.find(L'\r')))) {
      VARIANT xml; VariantInit(&xml); xml.vt = VT_BSTR;
      xml.bstrVal = SysAllocString(wordtext::comment_xml(text, font).c_str());
      if (xml.bstrVal) disp_call(range, L"InsertXML", DISPATCH_METHOD, nullptr, &xml);   // Word may refuse: left as it is
      VariantClear(&xml);
    }
    if (first) first->Release();
    if (paras) paras->Release();
    if (range) range->Release();
    if (comment) comment->Release();
  }
  if (comments) comments->Release();
  if (doc) doc->Release();
  if (window) window->Release();
}
// ---- Word: plain Rohingya text pasted with Ctrl+V ----
// Word finishes a paste before the keyboard can look at the pasted lines, so paste and repair were two Undo steps.
// For text that arrives without any formatting the keyboard therefore carries out the paste itself, inside one Undo
// record together with the repair: one Undo takes both back (measured by script 23 Dec 2026). Formatted text, and
// every paste made with the mouse, is left to Word as before.
static bool clipboard_is_plain_rohingya() {
  static const UINT rtf = RegisterClipboardFormatW(L"Rich Text Format"), html = RegisterClipboardFormatW(L"HTML Format");
  if (!IsClipboardFormatAvailable(CF_UNICODETEXT) || IsClipboardFormatAvailable(rtf) || IsClipboardFormatAvailable(html)) return false;
  bool found = false;
  if (OpenClipboard(nullptr)) {
    if (HANDLE data = GetClipboardData(CF_UNICODETEXT)) {
      if (const WCHAR *t = (const WCHAR *)GlobalLock(data)) {
        const size_t n = GlobalSize(data) / sizeof(WCHAR);
        for (size_t i = 0; i + 1 < n && i < 100000 && t[i] && !found; i++)
          found = t[i] == 0xD803 && t[i + 1] >= 0xDD00 && t[i + 1] <= 0xDD3F;
        GlobalUnlock(data);
      }
    }
    CloseClipboard();
  }
  return found;
}
// Pastes at the cursor and repairs the pasted lines as one Undo step. False when Word did not paste: nothing changed.
static bool word_paste_plain(HWND h) {
  IDispatch *window = word_window(h);
  IDispatch *sel = word_selection(window);
  IDispatch *app = window ? disp_get(window, L"Application") : nullptr;
  IDispatch *undo = app ? disp_get(app, L"UndoRecord") : nullptr;
  long story = -1, start = -1;
  bool pasted = false;
  if (sel && undo && disp_get_long(sel, L"StoryType", story) && disp_get_long(sel, L"Start", start)) {
    VARIANT name; VariantInit(&name); name.vt = VT_BSTR; name.bstrVal = SysAllocString(L"Paste");
    const bool open = SUCCEEDED(disp_call(undo, L"StartCustomRecord", DISPATCH_METHOD, nullptr, &name));
    VariantClear(&name);
    pasted = open && SUCCEEDED(disp_call(sel, L"Paste", DISPATCH_METHOD, nullptr));
    if (pasted) word_check_lines(h, story, start, false, true, undo);
    VARIANT still; VariantInit(&still);      // closed on every path, whatever happened above
    if (open && SUCCEEDED(disp_call(undo, L"IsRecordingCustomRecord", DISPATCH_PROPERTYGET, &still)) && still.vt == VT_BOOL && still.boolVal)
      disp_call(undo, L"EndCustomRecord", DISPATCH_METHOD, nullptr);
    VariantClear(&still);
  }
  trace("paste", pasted, story, 0);
  if (undo) undo->Release();
  if (app) app->Release();
  if (sel) sel->Release();
  if (window) window->Release();
  return pasted;
}
static void CALLBACK command_timer(HWND, UINT, UINT_PTR id, DWORD) {
  KillTimer(nullptr, id); g_command.timer = 0;
  trace("command", g_command.target && GetFocus() == g_command.target, g_command.story, g_command.start);
  if (g_command.target && GetFocus() == g_command.target) {
    word_check_lines(g_command.target, g_command.story, g_command.start);
    if (!word_lock_only()) word_check_comments(g_command.target);
  }
  g_command.target = nullptr; g_command.story = g_command.start = -1;
  InterlockedDecrement(&g_refs);
}
// Ctrl+Z: once Word has taken the step back, a selection it left on text this keyboard had marked is cleared.
static struct { HWND target = nullptr; UINT_PTR timer = 0; } g_undo;
static void CALLBACK undo_timer(HWND, UINT, UINT_PTR id, DWORD) {
  KillTimer(nullptr, id); g_undo.timer = 0;
  if (g_undo.target && GetFocus() == g_undo.target) word_cursor_after_undo(g_undo.target);
  g_undo.target = nullptr;
  InterlockedDecrement(&g_refs);
}
static void word_after_undo(HWND h) {
  if (!is_word_document(h) || !g_repair.active) return;
  g_undo.target = h;
  if (!g_undo.timer && (g_undo.timer = SetTimer(nullptr, 0, 100, undo_timer)) != 0) InterlockedIncrement(&g_refs);
}
// The lines stay remembered only while the person works with the mouse. Any key means they have moved on, and
// nothing is remembered. Ctrl+Z is the one exception: the first step back after a check takes the check's own change
// away, and the line must then be left alone; a further step takes back what the person did (a paste, a style).
static void word_forget_lines(bool step_back) {
  if (g_seen_lines.empty()) return;
  if (!step_back || ++g_seen_steps >= 2) g_seen_lines.clear();
}
// Called at key down, before Word has carried the command out: notes where the cursor is and checks 150 ms later.
static void word_after_command(HWND h) {
  if (!is_word_document(h)) return;
  if (g_command.target != h || !g_command.timer) {   // commands one after another: checked from the first one's place
    g_command.story = g_command.start = -1;
    IDispatch *window = word_window(h);
    IDispatch *sel = word_selection(window);
    if (sel) { disp_get_long(sel, L"StoryType", g_command.story); disp_get_long(sel, L"Start", g_command.start); }
    if (sel) sel->Release();
    if (window) window->Release();
  }
  g_command.target = h;
  if (!g_command.timer && (g_command.timer = SetTimer(nullptr, 0, 150, command_timer)) != 0) InterlockedIncrement(&g_refs);
}
// A change made without the keyboard: a style picked from the ribbon (Heading 1, Title and Normal turn a Rohingya
// line left-to-right), a paste from the menu. Word reports none of them, but it makes its text cursor anew right
// after each (measured 23 Dec 2026: every time for these, never for typing, a click or an arrow key), and Windows
// tells the program so. A moment after that, with no key pressed since, the lines at the cursor are checked.
// One watch per thread that has a keyboard of ours: Windows reports to the thread that asked, and each thread sees
// only its own focus.
static thread_local struct { HWND target = nullptr; UINT_PTR timer = 0; HWINEVENTHOOK hook = nullptr; int users = 0; DWORD quiet = 0; bool lines = false; bool late = false, was_late = false; bool owed = false; } g_watch;
static bool g_fonts_held = false;     // Undo or Redo was the last key: see watch_timer
// Word only: the watch stays on while another keyboard is switched on (see lock_keep). Then it looks after the font
// of Rohingya letters and nothing else.
static thread_local struct { bool kept = false; HHOOK keys = nullptr; } g_lock;
static LONG g_lock_pinned = 0;
static bool word_lock_only() { return g_lock.kept; }
// ---- Word: a font picked in the ribbon's font list for selected text that holds Rohingya letters ----
// Measured on 25 Dec 2026 in a Word without this keyboard. A font that declares Arabic and Hebrew support is written
// by Word into the right-to-left slot as well; it has no Rohingya letters, so Word puts its fallback font on them
// (Times New Roman, Arial, Calibri, Courier New, Segoe UI, Tahoma do it; Consolas, Verdana, Georgia, Cambria do
// not). No mark or style on the text stops that.
// Word carries the pick out itself; nothing is held back from it. (Holding the pick back and setting the font from
// here was tried: the next Enter key then replaced the selected text, measured 27 Dec 2026.) Just before Word gets
// the pick an undo record is opened, and as soon as Word has applied the font the Rohingya letters of the selected
// text get their font back inside that record. So the pick stays one undo step, and the selection is left in the
// state Word itself leaves it in. The record is closed after half a second if not before, and before the next key
// or mouse button reaches Word. For a name typed into a font box the screen is not redrawn in between.
// Looked at: the mouse button let go over a font name in a drop-down list of the ribbon or of the small toolbar,
// and the Enter key in a font box. Everything else is left to the font lock in watch_timer.
static const GUID IID_Accessible = {0x618736e0, 0x3c3d, 0x11cf, {0x81, 0x0c, 0x00, 0xaa, 0x00, 0x38, 0x9b, 0x71}};
static const UINT PICK_LOOK = WM_APP + 1;
static thread_local struct {
  HWND doc = nullptr;                    // the page that last had the focus
  WCHAR pressed[LF_FACESIZE] = {};       // the font under the mouse when the button went down
  HWND list = nullptr;                   // the drop-down the pick was made in; none when the name was typed
  HWND page = nullptr;                   // the page the pick being followed was made for
  HWND port = nullptr;                   // a window of our own: a message posted to it comes before timers and painting
  long story = 0, start = 0, end = 0;    // the text the font was picked for
  IDispatch *app = nullptr, *undo = nullptr;
  bool open = false;                     // the undo record is open
  bool hidden = false;                   // Word was told not to redraw
  bool given = false;                    // letters were given their font back
  bool closing = false;                  // only the record and the redrawing are still to be put back
  bool finish = false;                   // a key or button went down while a look was being made
  bool own = false;                      // the last thing done was a pick in the keyboard's own font box,
  long own_story = 0, own_start = 0, own_end = 0;   // for this text
  DWORD at = 0, back = 0;                // when the pick was seen, and when the page had the focus again
  UINT_PTR timer = 0;
  bool busy = false;
} g_pick;
static int CALLBACK font_found(const LOGFONTW *font, const TEXTMETRICW *, DWORD, LPARAM face) {
  wcscpy((WCHAR *)face, font->lfFaceName);
  return 0;
}
// True when a font of that name is installed.
static bool font_installed(const wchar_t *name) {
  LOGFONTW f = {};
  if (!name[0] || wcslen(name) >= LF_FACESIZE) return false;
  f.lfCharSet = DEFAULT_CHARSET;
  wcscpy(f.lfFaceName, name);
  WCHAR face[LF_FACESIZE] = {};
  HDC dc = GetDC(nullptr);
  if (dc) { EnumFontFamiliesExW(dc, &f, font_found, (LPARAM)face, 0); ReleaseDC(nullptr, dc); }
  return face[0] != 0;
}
// The name of the list item at the point.
static bool list_item_at(POINT at, WCHAR *name) {
  typedef HRESULT(WINAPI * AOFP)(POINT, IAccessible **, VARIANT *);
  static AOFP aofp = nullptr; static bool looked = false;
  if (!looked) { looked = true; HMODULE m = LoadLibraryW(L"oleacc.dll"); if (m) aofp = (AOFP)GetProcAddress(m, "AccessibleObjectFromPoint"); }
  IAccessible *item = nullptr;
  VARIANT child; VariantInit(&child);
  if (!aofp || FAILED(aofp(at, &item, &child)) || !item) return false;
  VARIANT role; VariantInit(&role);
  BSTR text = nullptr;
  const bool found = SUCCEEDED(item->get_accRole(child, &role)) && role.vt == VT_I4 && role.lVal == ROLE_SYSTEM_LISTITEM &&
                     SUCCEEDED(item->get_accName(child, &text)) && text && SysStringLen(text) > 0 && SysStringLen(text) < LF_FACESIZE;
  if (found) wcscpy(name, text);
  trace("pick", 3, role.vt == VT_I4 ? role.lVal : -1, found);   // recording: what was under the mouse
  if (text) SysFreeString(text);
  VariantClear(&role); VariantClear(&child);
  item->Release();
  return found;
}
// The text box is part of a combo box, as the font boxes of the ribbon and of the small toolbar are.
static bool in_combo_box(HWND box) {
  typedef HRESULT(WINAPI * AOFW)(HWND, DWORD, REFIID, void **);
  static AOFW aofw = nullptr; static bool looked = false;
  if (!looked) { looked = true; HMODULE m = LoadLibraryW(L"oleacc.dll"); if (m) aofw = (AOFW)GetProcAddress(m, "AccessibleObjectFromWindow"); }
  IAccessible *node = nullptr;
  if (!aofw || FAILED(aofw(box, (DWORD)OBJID_CLIENT, IID_Accessible, (void **)&node)) || !node) return false;
  bool found = false;
  for (int level = 0; level < 8 && node && !found; level++) {
    VARIANT self; VariantInit(&self); self.vt = VT_I4; self.lVal = CHILDID_SELF;
    VARIANT kind; VariantInit(&kind);
    found = SUCCEEDED(node->get_accRole(self, &kind)) && kind.vt == VT_I4 && kind.lVal == ROLE_SYSTEM_COMBOBOX;
    VariantClear(&kind);
    IDispatch *up = nullptr; IAccessible *parent = nullptr;
    if (!found && SUCCEEDED(node->get_accParent(&up)) && up) up->QueryInterface(IID_Accessible, (void **)&parent);
    if (up) up->Release();
    node->Release(); node = parent;
  }
  if (node) node->Release();
  trace("pick", 5, found, 0);     // recording: what the Enter key was pressed in
  return found;
}
// Where the selection is: which part of the document, and from where to where.
static bool word_selection_place(IDispatch *sel, long &story, long &start, long &end) {
  return sel && disp_get_long(sel, L"StoryType", story) && disp_get_long(sel, L"Start", start) && disp_get_long(sel, L"End", end);
}
// Ordinary selected text that holds Rohingya letters: true, and where it is.
static bool word_selection_holds_rohingya(HWND h, long &story, long &start, long &end) {
  IDispatch *window = word_window(h);
  IDispatch *sel = word_selection(window);
  VARIANT type; VariantInit(&type);
  const bool plain = sel && SUCCEEDED(disp_call(sel, L"Type", DISPATCH_PROPERTYGET, &type)) && type.vt == VT_I4 && type.lVal == 2;  // wdSelectionNormal
  VariantClear(&type);
  IDispatch *range = plain ? disp_get(sel, L"Range") : nullptr;
  std::wstring text;
  bool holds = false;
  if (range && word_selection_place(sel, story, start, end) && end - start <= 200000 && disp_get_str(range, L"Text", text))
    for (size_t i = 0; i < text.size() && !holds; i++) holds = is_rohingya_at(text, i);
  if (range) range->Release();
  if (sel) sel->Release();
  if (window) window->Release();
  return holds;
}
static bool class_is(HWND h, const wchar_t *name) {
  WCHAR c[40] = {};
  return h && GetClassNameW(h, c, 39) && wcscmp(c, name) == 0;
}
static bool word_redraw(IDispatch *app, bool on) {
  DISPID id; LPOLESTR n = const_cast<LPOLESTR>(L"ScreenUpdating");
  if (!app || FAILED(app->GetIDsOfNames(IID_NULL, &n, 1, LOCALE_USER_DEFAULT, &id))) return false;
  VARIANT v; VariantInit(&v); v.vt = VT_BOOL; v.boolVal = on ? VARIANT_TRUE : VARIANT_FALSE;
  DISPID put = DISPID_PROPERTYPUT;
  DISPPARAMS dp = {&v, &put, 1, 1};
  return SUCCEEDED(app->Invoke(id, IID_NULL, LOCALE_USER_DEFAULT, DISPATCH_PROPERTYPUT, &dp, nullptr, nullptr, nullptr));
}
static bool word_redraws(IDispatch *app) {
  VARIANT v; VariantInit(&v);
  const bool on = SUCCEEDED(disp_call(app, L"ScreenUpdating", DISPATCH_PROPERTYGET, &v)) && v.vt == VT_BOOL && v.boolVal != VARIANT_FALSE;
  VariantClear(&v);
  return on;
}
// Looks whether Word has applied the picked font, gives the Rohingya letters theirs back, and closes the undo
// record: when the page has the focus again and letters were given their font back, or a tenth of a second later
// with nothing to do (a font that leaves Rohingya alone); when the selection is another one; after half a second;
// or when `now` is set. Where Word refuses to close the record or to redraw, that is asked again at every look.
static void pick_look(bool now) {
  if (!g_pick.timer) return;
  if (g_pick.busy) { g_pick.finish = g_pick.finish || now; return; }
  g_pick.busy = true;                    // Word may hand out messages while it is asked
  const DWORD tick = GetTickCount(), waited = tick - g_pick.at;
  bool done = g_pick.closing || now;
  if (!g_pick.closing) {
    const HWND page = g_pick.page;
    const bool there = page && IsWindow(page);
    const bool closed = !g_pick.list || !IsWindow(g_pick.list) || !IsWindowVisible(g_pick.list);
    if (!g_pick.back && closed && there && GetFocus() == page) g_pick.back = tick ? tick : 1;
    IDispatch *window = there ? word_window(page) : nullptr;
    IDispatch *sel = word_selection(window);
    long story = 0, start = 0, end = 0;
    const bool read = word_selection_place(sel, story, start, end);
    const bool same = read && story == g_pick.story && start == g_pick.start && end == g_pick.end;
    IDispatch *range = same ? disp_get(sel, L"Range") : nullptr;
    if (range && word_fix_rohingya_font(range, g_pick.app, &g_pick.undo, &g_pick.open, 20000) > 0) g_pick.given = true;
    if (range) range->Release();
    if (sel) sel->Release();
    if (window) window->Release();
    done = done || g_pick.finish || !there || (read && !same) || waited >= 500 ||
           (g_pick.back && (g_pick.given || tick - g_pick.back >= 100));
  }
  if (done) {
    g_pick.closing = true;
    if (g_pick.open) {
      VARIANT on; VariantInit(&on);
      if (SUCCEEDED(disp_call(g_pick.undo, L"EndCustomRecord", DISPATCH_METHOD, nullptr)) ||
          (SUCCEEDED(disp_call(g_pick.undo, L"IsRecordingCustomRecord", DISPATCH_PROPERTYGET, &on)) && on.vt == VT_BOOL && on.boolVal == VARIANT_FALSE))
        g_pick.open = false;
      VariantClear(&on);
    }
    if (g_pick.hidden && word_redraw(g_pick.app, true)) g_pick.hidden = false;
    if (!g_pick.open && !g_pick.hidden) {
      if (g_pick.undo) g_pick.undo->Release();
      if (g_pick.app) g_pick.app->Release();
      g_pick.undo = g_pick.app = nullptr; g_pick.open = g_pick.hidden = false;
      KillTimer(nullptr, g_pick.timer); g_pick.timer = 0; InterlockedDecrement(&g_refs);
      if (g_pick.given && !now && !g_pick.finish) g_fonts_held = false;
      trace("pick", 4, g_pick.given, (long)waited);
    }
  }
  g_pick.busy = false;
}
static void CALLBACK pick_timer(HWND, UINT, UINT_PTR, DWORD) { pick_look(false); }
static LRESULT CALLBACK pick_port(HWND h, UINT message, WPARAM w, LPARAM l) {
  if (message == PICK_LOOK) { pick_look(false); return 0; }
  return DefWindowProcW(h, message, w, l);
}
// A pick is about to reach Word: the undo record is opened, and the looks are set going. `typed` also stops Word
// redrawing until the letters have their font back.
static void pick_begin(HWND list, bool typed, long story, long start, long end) {
  IDispatch *window = word_window(g_pick.doc);
  IDispatch *app = window ? disp_get(window, L"Application") : nullptr;
  IDispatch *undo = app ? disp_get(app, L"UndoRecord") : nullptr;
  bool open = false;
  if (undo) {
    VARIANT title; VariantInit(&title); title.vt = VT_BSTR; title.bstrVal = SysAllocString(L"Font");
    open = SUCCEEDED(disp_call(undo, L"StartCustomRecord", DISPATCH_METHOD, nullptr, &title));
    VariantClear(&title);
  }
  if (window) window->Release();
  if (open && (g_pick.timer = SetTimer(nullptr, 0, USER_TIMER_MINIMUM, pick_timer)) != 0) {
    InterlockedIncrement(&g_refs);
    g_pick.app = app; g_pick.undo = undo; g_pick.open = true;
    g_pick.page = g_pick.doc; g_pick.list = list; g_pick.story = story; g_pick.start = start; g_pick.end = end;
    g_pick.at = GetTickCount(); g_pick.back = 0;
    g_pick.given = g_pick.closing = g_pick.finish = false;
    if (typed && word_redraws(app)) g_pick.hidden = word_redraw(app, false);   // left alone where something else switched it off
    if (!g_pick.port) {
      g_pick.port = CreateWindowExW(0, L"Static", nullptr, 0, 0, 0, 0, 0, HWND_MESSAGE, nullptr, nullptr, nullptr);
      if (g_pick.port) SetWindowLongPtrW(g_pick.port, GWLP_WNDPROC, (LONG_PTR)pick_port);
    }
    if (g_pick.port) PostMessageW(g_pick.port, PICK_LOOK, 0, 0);
    return;
  }
  if (open) disp_call(undo, L"EndCustomRecord", DISPATCH_METHOD, nullptr);
  if (undo) undo->Release();
  if (app) app->Release();
}
// A drop-down list of the ribbon or of the small toolbar, opened from Word's own window while no dialog is up.
static bool pick_list(HWND list) {
  const HWND doc = g_pick.doc;
  return doc && IsWindow(doc) && is_word_document(doc) && IsWindowEnabled(GetAncestor(doc, GA_ROOT)) &&
         class_is(list, L"NetUIHWND") && class_is(GetAncestor(list, GA_ROOT), L"Net UI Tool Window");
}
// The mouse button going down in such a list: the font under it is noted.
static void pick_press(const MSG *m) {
  g_pick.pressed[0] = 0;
  if (g_pick.busy || g_pick.timer || !pick_list(m->hwnd)) return;
  g_pick.busy = true;
  WCHAR name[LF_FACESIZE] = {};
  if (list_item_at(m->pt, name)) wcscpy(g_pick.pressed, name);
  g_pick.busy = false;
}
// The mouse button let go in such a list, over the font name it went down on.
static void pick_made(const MSG *m) {
  WCHAR pressed[LF_FACESIZE];
  wcscpy(pressed, g_pick.pressed);
  g_pick.pressed[0] = 0;
  if (g_pick.busy || g_pick.timer || !pressed[0] || !pick_list(m->hwnd) || !auto_direction_on()) return;
  g_pick.busy = true;
  WCHAR name[LF_FACESIZE] = {};
  long story = 0, start = 0, end = 0;
  if (list_item_at(m->pt, name) && wcscmp(name, pressed) == 0 && font_installed(name) && !font_has_rohingya(name) &&
      word_selection_holds_rohingya(g_pick.doc, story, start, end)) pick_begin(GetAncestor(m->hwnd, GA_ROOT), false, story, start, end);
  g_pick.busy = false;
}
// The Enter key in a text box of Word's own: when it ends the name of a font without Rohingya letters, typed into
// a font box for selected text that holds them.
static void pick_typed(const MSG *m) {
  const HWND doc = g_pick.doc;
  if (g_pick.busy || g_pick.timer || !class_is(m->hwnd, L"RICHEDIT60W") || !doc || !IsWindow(doc) || !is_word_document(doc) ||
      !IsWindowEnabled(GetAncestor(doc, GA_ROOT)) || !auto_direction_on()) return;
  if (GetAncestor(m->hwnd, GA_ROOTOWNER) != GetAncestor(doc, GA_ROOT)) return;      // a box of this page's own window
  g_pick.busy = true;
  WCHAR name[LF_FACESIZE] = {};
  long story = 0, start = 0, end = 0;
  if (in_combo_box(m->hwnd) && SendMessageW(m->hwnd, WM_GETTEXTLENGTH, 0, 0) < LF_FACESIZE &&
      SendMessageW(m->hwnd, WM_GETTEXT, LF_FACESIZE, (LPARAM)name) > 0 && font_installed(name) && !font_has_rohingya(name) &&
      word_selection_holds_rohingya(doc, story, start, end)) pick_begin(nullptr, true, story, start, end);
  g_pick.busy = false;
}
static void CALLBACK watch_timer(HWND, UINT, UINT_PTR id, DWORD) {
  KillTimer(nullptr, id);
  if (id != g_watch.timer) return;       // replaced while this call was already on its way
  g_watch.timer = 0;
  HWND h = g_watch.target; g_watch.target = nullptr;
  const bool late = g_watch.late; g_watch.late = false;
  const bool owed = g_watch.owed; g_watch.owed = false;
  if (h && g_pick.timer) {               // a font pick is being followed: this check comes after it
    g_watch.target = h; g_watch.late = late; g_watch.owed = owed;
    if ((g_watch.timer = SetTimer(nullptr, 0, 250, watch_timer)) != 0) return;
  }
  // The look promised after a shortcut is made later, not dropped, when another key or the mouse came in between.
  if (h && owed && GetFocus() == h && (GetTickCount() - g_last_key < 400 || GetKeyState(VK_LBUTTON) < 0)) {
    g_watch.target = h; g_watch.late = late; g_watch.owed = true;
    if ((g_watch.timer = SetTimer(nullptr, 0, 450, watch_timer)) != 0) return;
  }
  if (h && GetFocus() == h && GetTickCount() - g_last_key >= 400 && GetKeyState(VK_LBUTTON) >= 0 &&
      !g_command.timer && !g_undo.timer && is_word_document(h))
  {
    if (!g_lock.kept) {
      if (g_watch.lines) word_check_lines(h, -1, -1, true);
      word_check_comments(h, !g_watch.lines);
    }
    // A font picked for text that holds Rohingya letters: Word reports nothing, but the focus goes to the font box
    // and back (measured 24 Dec 2026). Where the font has no Rohingya letters Word writes its fallback font onto
    // them; they get the Rohingya font back here, at once, not at the next typed key. English text is not touched.
    // After Undo or Redo the letters are left as that step left them, until another key is pressed: otherwise each
    // Undo would be answered by a new repair and the person could never step back past it.
    if (!g_fonts_held) {
      IDispatch *window = word_window(h);
      IDispatch *sel = word_selection(window);
      IDispatch *app = window ? disp_get(window, L"Application") : nullptr;
      IDispatch *picked = sel ? disp_get(sel, L"Range") : nullptr;     // the text the font was picked for comes first
      const int given_back = picked ? word_fix_rohingya_font(picked, app) : 0;
      if (sel) word_fix_fonts_near(window, sel);
      trace("fonts", given_back, g_lock.kept, (long)(GetTickCount() - g_last_key));   // recording: when the lock acted
      if (picked) picked->Release();
      if (app) app->Release();
      if (sel) sel->Release();
      if (window) window->Release();
    }
    g_watch.quiet = GetTickCount();   // the check moves the cursor itself: those moves are not looked at again
    g_watch.was_late = late;
  }
  g_watch.lines = false;
  InterlockedDecrement(&g_refs);
}
static thread_local Suggestions *g_row = nullptr;    // the suggestion row of the keyboard switched on in this thread
// What the keyboard remembers of its own typing (Suggestions::typed) holds only while the cursor stays where the
// typing left it. Keys that move it are seen by the keyboard itself; a mouse button going down is seen here. Only
// the fact that a button went down is used: not where, and nothing of the text.
static thread_local HHOOK g_typed_watch = nullptr;
static LRESULT CALLBACK typed_mouse(int code, WPARAM message, LPARAM info) {
  if (code == HC_ACTION && g_row) switch (message) {
    case WM_LBUTTONDOWN: case WM_LBUTTONDBLCLK: case WM_RBUTTONDOWN: case WM_RBUTTONDBLCLK: case WM_MBUTTONDOWN:
    case WM_MBUTTONDBLCLK: case WM_XBUTTONDOWN: case WM_XBUTTONDBLCLK: case WM_NCLBUTTONDOWN: case WM_NCLBUTTONDBLCLK:
    case WM_NCRBUTTONDOWN: case WM_NCMBUTTONDOWN: case WM_NCXBUTTONDOWN: g_row->typed.clear();
  }
  return CallNextHookEx(nullptr, code, message, info);
}
static void typed_watch() {
  if (!g_typed_watch) g_typed_watch = SetWindowsHookExW(WH_MOUSE, typed_mouse, nullptr, GetCurrentThreadId());
}
static void typed_watch_end() {
  if (g_typed_watch) { UnhookWindowsHookEx(g_typed_watch); g_typed_watch = nullptr; }
}
static bool keyboard_on_here() { return g_row != nullptr; }
// ---- Word: the keyboard stays on after a visit to the ribbon ----
// Measured 29 Dec 2026: with the keyboard on, putting the cursor into a text box of Word's ribbon (the font box is
// enough, nothing need be picked) and coming back leaves another keyboard switched on, and the next letters come
// out Latin until the person switches again. The person did not switch. So when the keyboard goes off while the
// focus is away from the page, or just after it is back, with no switching key pressed and no other program in
// between, it is switched on again once the page has the focus. Which keyboard is really on is read from Windows.
// A switch the person makes is not undone.
#ifndef TF_IPPMF_FORSESSION
#define TF_IPPMF_FORSESSION 0x20000000
#endif
#ifndef TF_IPPMF_DONTCARECURRENTINPUTLANGUAGE
#define TF_IPPMF_DONTCARECURRENTINPUTLANGUAGE 0x00000004
#endif
static LANGID configured_langid();
static bool is_word_process();
// Shared by the programs of the sign-in session: see "The choice of keyboard goes with the person" below.
struct CarryMark {
  volatile LONG wanted;            // the person's last own choice was this keyboard
  volatile LONG language;          // the language entry it was on under
  volatile LONG seat;              // the window in front, when a program that reads the mark looks after it
  volatile LONG served;            // the time of the window change the keyboard was last switched on for
  volatile LONG lit;               // the window in front, once the keyboard is known to be on in it
  volatile LONG dark_at;           // when the keyboard last went off in a window in front
  volatile LONG key_at;            // when a switching key last went down, and no window has changed since (0: none)
  volatile LONG told;              // the last word heard from a program that cannot read the mark
};
static CarryMark *carry_mark();
static bool carry_hear(CarryMark *mark);
static bool trace_on();
static thread_local struct {
  bool wanted = false;             // the keyboard was on in the page, and the person has not switched since
  bool away = false;               // the focus has been on something other than a page since
  LANGID language = 0;             // the language entry it was on under
  UINT_PTR timer = 0; int looks = 0;
  HWINEVENTHOOK front = nullptr;
} g_stay;
static bool stay_here() { static const bool word = is_word_process(); return word; }   // not Outlook: its page has the same class
static bool stay_in_front() {
  DWORD process = 0;
  const HWND front = GetForegroundWindow();
  return front && GetWindowThreadProcessId(front, &process) && process == GetCurrentProcessId();
}
static void CALLBACK stay_timer(HWND, UINT, UINT_PTR id, DWORD);
static void stay_look(bool first = false);
static void stay_look_in(UINT wait) {
  if (g_stay.timer) { KillTimer(nullptr, g_stay.timer); InterlockedDecrement(&g_refs); }
  if ((g_stay.timer = SetTimer(nullptr, 0, wait, stay_timer)) != 0) InterlockedIncrement(&g_refs);
}
static void stay_switched(bool on) {       // switched on or off: a hint only, the keyboard that is really on decides
  if (!stay_here()) return;
  const bool page = is_word_document(GetFocus());
  if (on) {
    g_stay.wanted = g_stay.language != 0 && stay_in_front();   // not when switched on in the background
    if (page && !g_stay.away) { g_stay.looks = 0; stay_look_in(40); }
  } else if ((page && !g_stay.away) || !stay_in_front()) g_stay.wanted = false;   // switched off in the page, or from outside
}
static void stay_key(const MSG *m) {       // the person switches keyboards (a key going down)
  if (m->message != WM_KEYDOWN && m->message != WM_SYSKEYDOWN) return;
  const WPARAM vk = m->wParam;
  // Windows switches on left Alt+Shift; right Alt with Shift is typing (the English signs).
  const bool alt_shift = !down(VK_RMENU) && ((vk == VK_SHIFT && down(VK_MENU)) || (vk == VK_MENU && down(VK_SHIFT)));
  const bool ctrl_shift = (vk == VK_SHIFT && down(VK_CONTROL)) || (vk == VK_CONTROL && down(VK_SHIFT));
  if (vk != VK_LWIN && vk != VK_RWIN && !alt_shift && !(ctrl_shift && ctrl_shift_is_taken())) return;
  g_stay.wanted = false;
  if (is_word_document(GetFocus())) { g_stay.away = false; g_stay.looks = 0; stay_look_in(600); }
}
static void CALLBACK stay_front(HWINEVENTHOOK, DWORD, HWND h, LONG, LONG, DWORD, DWORD) {   // another program came to the front
  DWORD process = 0;
  if (h) GetWindowThreadProcessId(h, &process);
  if (process && process != GetCurrentProcessId()) { g_stay.wanted = false; g_stay.away = false; }
}
static void stay_look(bool first) {
  static thread_local bool busy = false;   // switching the keyboard on can bring the next focus report with it
  if (busy) return;
  if (!is_word_document(GetFocus()) || !stay_in_front()) return;      // the next return looks
  for (int vk : {VK_LWIN, VK_RWIN, VK_MENU}) if (GetAsyncKeyState(vk) & 0x8000) { stay_look_in(300); return; }
  busy = true;
  ITfInputProcessorProfileMgr *mgr = nullptr;
  if (FAILED(CoCreateInstance(CLSID_TF_InputProcessorProfiles, nullptr, CLSCTX_INPROC_SERVER, IID_ITfInputProcessorProfileMgr, (void **)&mgr))) { busy = false; return; }
  TF_INPUTPROCESSORPROFILE now = {};
  const bool read = mgr->GetActiveProfile(GUID_TFCAT_TIP_KEYBOARD, &now) == S_OK;
  const bool ours = read && now.dwProfileType == TF_PROFILETYPE_INPUTPROCESSOR && now.clsid == CLSID_RLI && now.guidProfile == GUID_PROFILE;
  const int look = g_stay.looks++;
  trace("keyboard", 3, read ? ours : -1, look);            // recording: which keyboard is on when the page has the focus
  if (CarryMark *mark = carry_mark()) if (!ours && !mark->wanted) g_stay.wanted = false;   // the person chose another keyboard elsewhere
  if (ours) { g_stay.wanted = true; g_stay.language = now.langid; }
  else if (read && g_stay.away && g_stay.wanted && g_stay.language && look < 2) {
    const LANGID language = g_stay.language;
    // The first time for this thread only, the second time for the whole desktop.
    const HRESULT hr = mgr->ActivateProfile(TF_PROFILETYPE_INPUTPROCESSOR, language, CLSID_RLI, GUID_PROFILE, nullptr,
                                            TF_IPPMF_DONTCARECURRENTINPUTLANGUAGE | (look ? TF_IPPMF_FORSESSION : 0));
    // Under another input language Windows only notes the keyboard until that language is switched on.
    ITfInputProcessorProfiles *profiles = nullptr;
    LANGID current = 0;
    if (hr == S_OK && SUCCEEDED(mgr->QueryInterface(IID_ITfInputProcessorProfiles, (void **)&profiles))) {
      if (SUCCEEDED(profiles->GetCurrentLanguage(&current)) && current != language) profiles->ChangeCurrentLanguage(language);
      profiles->Release();
    }
    trace("keyboard", 2, hr, language);                    // recording: switched on again after a visit to the ribbon
  }
  mgr->Release();
  busy = false;
  // Found on at the first look: looked at once more before it counts, the switch-off can come just after the return.
  if (first && ours && g_stay.away) { g_stay.looks = 0; stay_look_in(40); return; }
  if (g_stay.away && g_stay.wanted && look < 2) { stay_look_in(300); return; }
  g_stay.away = false;
  if (read && !ours) g_stay.wanted = false;
}
static void CALLBACK stay_timer(HWND, UINT, UINT_PTR id, DWORD) {
  KillTimer(nullptr, id);
  if (id != g_stay.timer) return;
  g_stay.timer = 0; InterlockedDecrement(&g_refs);
  stay_look();
}
static void stay_focus() {                 // the focus moved inside Word
  const HWND focus = GetFocus();
  if (!focus || !stay_here()) return;
  if (!is_word_document(focus)) { g_stay.away = true; g_stay.looks = 0; return; }
  if (g_stay.wanted && !g_stay.away) return;
  // Back from the ribbon with the keyboard wanted: looked at now, not a moment later. A letter typed within a
  // tenth of a second of coming back was still Latin (measured 29 Dec 2026).
  if (g_stay.wanted && g_stay.away && g_stay.looks == 0) {    // the first report of this return only
    if (g_stay.timer) { KillTimer(nullptr, g_stay.timer); g_stay.timer = 0; InterlockedDecrement(&g_refs); }
    stay_look(true);
    return;
  }
  if (g_stay.timer) return;
  if (!g_stay.away) g_stay.looks = 0;
  stay_look_in(40);
}
static void CALLBACK watch_event(HWINEVENTHOOK, DWORD event, HWND, LONG object, LONG, DWORD, DWORD) {
  // Excel has closed the cell (Enter, Tab, a click on another cell): the row that belonged to it goes.
  if (event == EVENT_OBJECT_FOCUS) InterlockedIncrement(&g_text_moves);
  if (event == EVENT_OBJECT_FOCUS && g_row) g_row->typed.clear();     // another window, or another cell of a sheet
  if (event == EVENT_OBJECT_FOCUS && g_row && g_row->visible() && is_excel_sheet(GetFocus())) sug_hide(*g_row);
  // Made anew (create, destroy): a style or a paste. Hidden or shown: a comment was posted, or the person clicked
  // back on the page; then only a new comment is looked for.
  // A reply posted with its button moves none of these, only the focus (measured 23 Dec 2026): the same cheap look.
  const bool caret = object == OBJID_CARET;
  const bool anew = caret && (event == EVENT_OBJECT_CREATE || event == EVENT_OBJECT_DESTROY);
  const bool shown = caret && (event == EVENT_OBJECT_SHOW || event == EVENT_OBJECT_HIDE);
  if (!anew && !shown && event != EVENT_OBJECT_FOCUS && event != EVENT_OBJECT_REORDER) return;
  const DWORD now = GetTickCount();
  // Typing is looked after key by key. The focus coming back is different: a font name typed into the font box ends
  // with Enter, and the look that follows must not be lost to that key; it is made a little later instead.
  const bool back = event == EVENT_OBJECT_FOCUS && now - g_last_key < 400;
  // The focus moved with no key pressed: the person works with the mouse, and a wait after Undo is over.
  if (event == EVENT_OBJECT_FOCUS && !back) g_fonts_held = false;
  if (event == EVENT_OBJECT_FOCUS && is_word_document(GetFocus())) g_pick.doc = GetFocus();
  if (event == EVENT_OBJECT_FOCUS) stay_focus();
  if ((now - g_last_key < 400 && !back) || !auto_direction_on()) return;
  // Half a second after a check its own cursor moves arrive, and they are not answered. But a change the person
  // makes in that half second (a style right after a pick, measured 27 Dec 2026: left unrepaired 3 of 3) arrives the
  // same way. So one more look is made when the half second is over, and only one: the moves that look causes are
  // dropped.
  UINT wait = back ? 450 : 250;
  bool late = false;
  if (now - g_watch.quiet < 500) {
    if (g_watch.was_late) return;
    wait += 500 - (now - g_watch.quiet);
    late = true;
  }
  HWND h = GetFocus();
  if (!h) return;
  if (g_watch.timer && g_watch.target == h) { g_watch.lines = g_watch.lines || anew; return; }
  if (g_watch.timer) { KillTimer(nullptr, g_watch.timer); g_watch.timer = 0; InterlockedDecrement(&g_refs); }
  g_watch.target = h; g_watch.lines = anew; g_watch.late = late;
  if ((g_watch.timer = SetTimer(nullptr, 0, wait, watch_timer)) != 0) InterlockedIncrement(&g_refs);
}
// ---- The choice of keyboard goes with the person from window to window ----
// Measured 29 Dec 2026. Windows has no Rohingya language, so the keyboard stands on an entry Windows only lends
// ("Private use"), and Windows does not keep that entry as the input method of the whole desktop: every window
// that gets the focus is put back on English within 16 ms, and a new window starts on English. Nothing in the
// person's keyboard list changes this (four ways were tried). So the keyboard carries the choice itself.
// A mark shared by the programs of the sign-in session says that the person's last own choice was this keyboard.
// It is set when they switch it on and cleared when they switch away from it. While it is set:
//   when a window comes to the front, one of the programs that hold the keyboard asks Windows to switch it on
//   for the session, which reaches that window, also a new one;
//   a window that Windows has put back on English right after it came to the front switches itself on again;
//   a program that is only just starting is not ready for the request, so it is repeated a few times until the
//   keyboard is on in the window in front (measured: a freshly started Notepad stayed on English).
// Windows does not always report that a window came to the front (measured: the first change to Word after the
// keyboard was switched on, 3 of 3). The focus arriving in a window that was not known to be in front counts the same.
// The person's own step is told from everything else by what came just before: a switching key with no window
// change after it, or Windows' list of keyboards. A switch-off with neither is answered by switching on again.
// A program that cannot read the mark does none of this. When the list of keyboards opens over a window of such
// a program the mark is cleared, because what is chosen there cannot be seen.
static CarryMark *carry_mark() {
  static CarryMark *mark = []() -> CarryMark * {
    // A packaged program in its own container would get a mark of its own, which says nothing.
    HANDLE token = nullptr; DWORD boxed = 0, got = 0;
    if (!OpenProcessToken(GetCurrentProcess(), TOKEN_QUERY, &token)) return nullptr;
    const bool known = GetTokenInformation(token, (TOKEN_INFORMATION_CLASS)29 /* TokenIsAppContainer */, &boxed, sizeof(boxed), &got) != 0;
    CloseHandle(token);
    if (!known || boxed) return nullptr;
    // Open to every program of the signed-in person, whichever of them makes it first, an elevated one too.
    SECURITY_ATTRIBUTES sa = {sizeof(sa), nullptr, FALSE};
    if (!ConvertStringSecurityDescriptorToSecurityDescriptorW(L"D:(A;;GA;;;IU)(A;;GA;;;SY)(A;;GA;;;BA)S:(ML;;NW;;;LW)", SDDL_REVISION_1,
                                                              &sa.lpSecurityDescriptor, nullptr)) return nullptr;
    // One page, whatever the mark holds: a program still running an earlier build shares the same page.
    HANDLE map = CreateFileMappingW(INVALID_HANDLE_VALUE, &sa, PAGE_READWRITE, 0, 4096, L"Local\\RohingyaPhoneticKeyboard.Choice.2");
    LocalFree(sa.lpSecurityDescriptor);
    if (!map) return nullptr;
    void *view = MapViewOfFile(map, FILE_MAP_READ | FILE_MAP_WRITE, 0, 0, 0);
    MEMORY_BASIC_INFORMATION page = {};
    if (view && (!VirtualQuery(view, &page, sizeof(page)) || page.RegionSize < sizeof(CarryMark))) return nullptr;
    return (CarryMark *)view;
  }();
  return mark;
}
// Test builds before 2.0.21 kept the mark on another page and do not hear a program in a container. A program
// still running one of them until it is closed is kept from carrying anything: its mark is held clear.
static void carry_clear_earlier() {
  static volatile LONG *earlier = nullptr;
  if (!earlier) {
    if (HANDLE map = OpenFileMappingW(FILE_MAP_READ | FILE_MAP_WRITE, FALSE, L"Local\\RohingyaPhoneticKeyboard.Choice")) {
      earlier = (volatile LONG *)MapViewOfFile(map, FILE_MAP_READ | FILE_MAP_WRITE, 0, 0, sizeof(LONG));
      CloseHandle(map);
    }
  }
  if (earlier) InterlockedExchange(earlier, 0);
}
// The person chose another keyboard.
static bool carry_clear(CarryMark *mark) {
  carry_clear_earlier();
  return InterlockedExchange(&mark->wanted, 0) != 0;
}
// The mark can be written by any program of the session: only a language number the keyboard is registered under counts.
static LANGID carry_language(const CarryMark *mark) {
  const LANGID id = (LANGID)mark->language;
  return id == 0x2000 || id == 0x2400 || id == 0x2800 || id == 0x2C00 || id == 0x0409 || (id && id == configured_langid()) ? id : 0;
}
static thread_local struct {
  HWINEVENTHOOK hook = nullptr;
  HWND last = nullptr;             // the last window in front, Windows' list of keyboards apart
  bool mine = false;               // and it is one this thread looks after
  bool list = false;               // the list of keyboards is in front, or was and no other window has come since
  DWORD list_at = 0;               // when the list was last seen in front (0: never)
  DWORD own_at = 0;                // when a window of this thread last came to the front (0: never)
  DWORD off_at = 0;                // when the keyboard was last switched off here (0: never)
  bool off_mine = false, off_ribbon = false, off_front = false;   // as things were at that moment
  bool on = false;                 // the keyboard is switched on in this thread
  int tries = 0;                   // times it switched itself on again lately
  DWORD tries_at = 0;
  HHOOK keys = nullptr;
  DWORD key_local = 0;             // the same as the mark's key_at, kept here in a program that cannot read the mark
  int keys_seen = 0, fronts_seen = 0;   // for fault finding in such a program
  DWORD front_at = 0, doc_at = 0;       // when a window last came to the front, when the text in focus last changed
  UINT_PTR judge = 0, session = 0;
  UINT_PTR again = 0;              // the request for the session is repeated for the window in front
  HWND again_for = nullptr; int again_n = 0;
  DWORD again_pid = 0;             // the program that window belongs to
  HWINEVENTHOOK focus = nullptr;
  bool by_focus = false;           // the window in front was learnt from the focus, Windows' report may still follow
  bool busy = false;
} g_carry;
static bool carry_is_list(HWND h) {
  WCHAR kind[64] = {};
  return h && GetClassNameW(h, kind, 64) && wcscmp(kind, L"Shell_InputSwitchTopLevelWindow") == 0;
}
// A window this thread looks after: its own, or one whose input it shares (a text field inside another program's frame).
static bool carry_is_mine(HWND h) {
  return h && (GetWindowThreadProcessId(h, nullptr) == GetCurrentThreadId() || GetActiveWindow() == h);
}
static ITfInputProcessorProfileMgr *carry_mgr() {       // also in a thread that has not started COM
  using Make = HRESULT (WINAPI *)(ITfInputProcessorProfiles **);
  static const Make make = (Make)(void *)GetProcAddress(GetModuleHandleW(L"msctf.dll"), "TF_CreateInputProcessorProfiles");
  ITfInputProcessorProfiles *profiles = nullptr; ITfInputProcessorProfileMgr *mgr = nullptr;
  if (make && SUCCEEDED(make(&profiles)) && profiles) { profiles->QueryInterface(IID_ITfInputProcessorProfileMgr, (void **)&mgr); profiles->Release(); }
  return mgr;
}
// Switches the keyboard on: for the whole session, or for this thread only.
static HRESULT carry_switch_on(bool session) {
  CarryMark *mark = carry_mark();
  const LANGID language = mark ? carry_language(mark) : 0;
  if (!language || g_carry.busy) return E_FAIL;
  ITfInputProcessorProfileMgr *mgr = carry_mgr();
  if (!mgr) return E_FAIL;
  HRESULT hr = E_ABORT;
  g_carry.busy = true;
  if (mark->wanted)                // still the person's choice at this very moment
    hr = mgr->ActivateProfile(TF_PROFILETYPE_INPUTPROCESSOR, language, CLSID_RLI, GUID_PROFILE, nullptr,
                              TF_IPPMF_DONTCARECURRENTINPUTLANGUAGE | (session ? TF_IPPMF_FORSESSION : 0));
  g_carry.busy = false;
  mgr->Release();
  return hr;
}
// The keyboard that is on in this thread: 1 this one, 0 another, -1 not known.
static int carry_ours(LANGID *language = nullptr, TF_INPUTPROCESSORPROFILE *other = nullptr) {
  ITfInputProcessorProfileMgr *mgr = carry_mgr();
  if (!mgr) return -1;
  TF_INPUTPROCESSORPROFILE now = {};
  const bool read = mgr->GetActiveProfile(GUID_TFCAT_TIP_KEYBOARD, &now) == S_OK;
  mgr->Release();
  if (!read) return -1;
  const bool ours = now.dwProfileType == TF_PROFILETYPE_INPUTPROCESSOR && now.clsid == CLSID_RLI && now.guidProfile == GUID_PROFILE;
  if (ours && language) *language = now.langid;
  if (!ours && other) *other = now;
  return ours;
}
#ifdef RLI_RECORDER
static LANGID route_language() { LANGID language = 0; carry_ours(&language); return language; }
#endif
// The keyboard Windows itself puts a window on: a plain layout of the default input language.
static bool carry_is_plain(const TF_INPUTPROCESSORPROFILE &now) {
  HKL first = nullptr;
  if (!SystemParametersInfoW(SPI_GETDEFAULTINPUTLANG, 0, &first, 0) || !first) return true;    // not known: no sign of a choice
  return now.dwProfileType == TF_PROFILETYPE_KEYBOARDLAYOUT && now.langid == LOWORD((UINT_PTR)first);
}
// One window change is answered once, by whichever program gets to it first.
static bool carry_claim(CarryMark *mark, DWORD time) {
  for (;;) {
    const LONG seen = mark->served;
    if (seen && (LONG)(time - (DWORD)seen) <= 0) return false;
    if (InterlockedCompareExchange(&mark->served, (LONG)time, seen) == seen) return true;
  }
}
// The keyboard went off in this thread a moment ago: by Windows' own step, or by the person?
static void carry_decide(bool may_switch_on) {
  CarryMark *mark = carry_mark();
  if (!mark || !g_carry.off_at || !g_carry.off_mine) return;        // in the background or closing: nothing is concluded
  TF_INPUTPROCESSORPROFILE now = {};
  const int ours = carry_ours(nullptr, &now);
  if (ours > 0 || (ours < 0 && g_carry.on)) return;                  // on again already
  // The person's own switch shows in three ways only: a switching key pressed just before (the Windows key,
  // Alt+Shift, Ctrl+Shift) with no window change since, Windows' list of keyboards, or a keyboard other than
  // the one Windows itself falls back to. Everything else that switches the keyboard off is not theirs: Windows
  // putting the window back on English, a tab closing, a focus that arrives late (measured 29 Dec 2026: each of
  // these was taken for the person's switch, and the keyboard went off everywhere).
  const LONG key = mark->key_at;
  const bool keys = key && g_carry.off_front && g_carry.off_at - (DWORD)key < 1000;
  const bool listed = g_carry.list || (g_carry.list_at && g_carry.off_at - g_carry.list_at < 2000);
  // Not in the moment a window came to the front: what Windows puts a window on is measured on one computer only.
  const LONG gap = (LONG)(g_carry.off_at - g_carry.own_at);
  const bool other = ours == 0 && !(g_carry.own_at && gap > -100 && gap < 100) && !carry_is_plain(now);
  g_carry.list = false;
  if (keys || listed || other) {
    carry_clear(mark);
    if (key) InterlockedCompareExchange(&mark->key_at, 0, key);
    trace("carry", 4, listed ? 1 : keys ? 2 : 3, other ? now.langid : 0);
    return;
  }
  if (ours < 0) return;                                              // not known which keyboard is on: left alone
  // A text box of an Office ribbon switches the keyboard off by itself (measured in Word): looked after there.
  if (g_carry.off_ribbon || (stay_here() && g_stay.wanted)) return;
  if (!may_switch_on || !mark->wanted) return;
  // Switched on again, a few times at most in two seconds: a program that insists is left alone.
  const DWORD tick = GetTickCount();
  if (tick - g_carry.tries_at > 2000) { g_carry.tries = 0; g_carry.tries_at = tick; }
  if (g_carry.tries++ < 3) trace("carry", 3, carry_switch_on(false), g_carry.tries);
}
// A switching key going down in this thread. Only the moment is noted, never which other keys are typed, and
// every key goes on untouched.
static LRESULT CALLBACK carry_key(int code, WPARAM vk, LPARAM state) {
  if (code == HC_ACTION && !(state & 0x80000000)) {
    CarryMark *mark = carry_mark();
    // Right Alt is the keyboard's own key for signs (right Alt+Shift+1): Windows switches keyboards with the left
    // Alt and Shift. Taken for a switch, it left the keyboard off at the next change of window (measured 1 Jan 2027
    // in Excel: after right Alt+Shift+1 and Enter the keyboard stayed off, 1 of 5 trials right).
    const bool right_alt = vk == VK_MENU ? (state & (1L << 24)) != 0 : down(VK_RMENU);
    const bool alt_shift = !right_alt && ((vk == VK_SHIFT && down(VK_MENU)) || (vk == VK_MENU && down(VK_SHIFT)));
    const bool ctrl_shift = (vk == VK_SHIFT && down(VK_CONTROL)) || (vk == VK_CONTROL && down(VK_SHIFT));
    const bool held = down(VK_LWIN) || down(VK_RWIN) || (down(VK_SHIFT) && (down(VK_CONTROL) || down(VK_MENU)));
    const bool switching = vk == VK_LWIN || vk == VK_RWIN || alt_shift || (ctrl_shift && ctrl_shift_is_taken());
    // Another key with them is a shortcut of the program (Alt+Shift+arrow, Ctrl+Shift+F), not a switch.
    const bool shortcut = !switching && held && vk != VK_SPACE && vk != VK_SHIFT && vk != VK_CONTROL && vk != VK_MENU;
    if (switching || shortcut) {
      const DWORD at = switching ? GetTickCount() | 1 : 0;
      if (mark) InterlockedExchange(&mark->key_at, (LONG)at); else { g_carry.key_local = at; g_carry.keys_seen++; }
    }
  }
  return CallNextHookEx(nullptr, code, vk, state);
}
// A key the keyboard itself has turned into text: whatever was held with it, the press was typing, not a switch.
static void carry_key_was_typing() {
  CarryMark *mark = carry_mark();
  if (mark) InterlockedExchange(&mark->key_at, 0); else g_carry.key_local = 0;
}
// A program started in the last five seconds: the only kind that is asked again.
static bool carry_is_new(HWND h) {
  DWORD pid = 0;
  GetWindowThreadProcessId(h, &pid);
  HANDLE process = pid ? OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, FALSE, pid) : nullptr;
  if (!process) return false;
  FILETIME made, ended, kernel, user, now;
  bool young = false;
  if (GetProcessTimes(process, &made, &ended, &kernel, &user)) {
    GetSystemTimeAsFileTime(&now);
    const ULONGLONG a = ((ULONGLONG)made.dwHighDateTime << 32) | made.dwLowDateTime, b = ((ULONGLONG)now.dwHighDateTime << 32) | now.dwLowDateTime;
    young = b >= a && b - a < 50000000ULL;
  }
  CloseHandle(process);
  return young;
}
static void carry_again_stop() {
  if (g_carry.again) { KillTimer(nullptr, g_carry.again); g_carry.again = 0; InterlockedDecrement(&g_refs); }
}
// The window in front may belong to a program that was not ready for the request: asked again, a few times.
static void CALLBACK carry_again(HWND, UINT, UINT_PTR id, DWORD) {
  static const UINT waits[] = {30, 50, 170, 350, 900};    // 30, 80, 250, 600 and 1500 ms after the window came to the front
  KillTimer(nullptr, id);
  if (id != g_carry.again) return;
  g_carry.again = 0; InterlockedDecrement(&g_refs);
  CarryMark *mark = carry_mark();
  HWND h = g_carry.again_for;
  if (mark && mark->wanted) carry_hear(mark);                         // an English chosen meanwhile in a Store app
  if (!mark || !mark->wanted || !h) return;
  // A program that is starting may put another of its windows in front without Windows saying so.
  const HWND front = GetForegroundWindow();
  DWORD is = 0;
  if (front && front != h && GetWindowThreadProcessId(front, &is) && is == g_carry.again_pid && !carry_is_list(front)) h = g_carry.again_for = front;
  const int stop = front != h ? 1 : mark->lit == HandleToLong(h) ? 2 : !carry_is_new(h) ? 3 : 0;
  if (stop) { trace("carry", 5, -stop, g_carry.again_n); return; }
  // The keyboard has just gone off in the window in front: whether the person did that is being looked at.
  if (mark->dark_at && GetTickCount() - (DWORD)mark->dark_at < 300) {
    if ((g_carry.again = SetTimer(nullptr, 0, 150, carry_again)) != 0) InterlockedIncrement(&g_refs);
    return;
  }
  trace("carry", 5, carry_switch_on(true), g_carry.again_n);
  if (++g_carry.again_n < (int)(sizeof(waits) / sizeof(waits[0])) &&
      (g_carry.again = SetTimer(nullptr, 0, waits[g_carry.again_n], carry_again)) != 0) InterlockedIncrement(&g_refs);
}
static void CALLBACK carry_front(HWINEVENTHOOK, DWORD, HWND h, LONG, LONG, DWORD, DWORD time) {   // a window came to the front
  if (!h) return;
  CarryMark *mark = carry_mark();
  if (!mark) return;
  carry_clear_earlier();
  if (carry_is_list(h)) {              // Windows' list of keyboards: the person is choosing
    carry_again_stop();
    g_carry.list = true; g_carry.list_at = GetTickCount() | 1;
    // Over a window no program that reads the mark looks after: what is chosen there will not be seen.
    if (g_carry.last && HandleToLong(g_carry.last) != mark->seat && carry_clear(mark)) trace("carry", 4, 5, 0);
    return;
  }
  if (g_carry.list && h == g_carry.last) { g_carry.list = false; g_carry.list_at = GetTickCount() | 1; return; }   // back from the list
  // Answered already when the focus arrived in it, and Windows' report follows.
  const bool twin = g_carry.by_focus && !g_carry.list && h == g_carry.last && g_carry.mine && GetTickCount() - g_carry.own_at < 200;
  g_carry.by_focus = false;
  if (twin) { g_carry.own_at = GetTickCount() | 1; return; }
  carry_again_stop();
  g_carry.list = false; g_carry.last = h;
  const bool mine = carry_is_mine(h);
  // A switch-off not yet looked at belongs to the window that was in front until now.
  if (!mine && g_carry.judge) {
    KillTimer(nullptr, g_carry.judge); g_carry.judge = 0; InterlockedDecrement(&g_refs);
    carry_decide(false);
  }
  // A switching key pressed before this window change was for something else (the Start menu, Windows+D).
  const LONG key = mark->key_at;
  if (key && (LONG)(time - (DWORD)key) >= 0) InterlockedCompareExchange(&mark->key_at, 0, key);
  g_carry.list_at = 0;              // and so was the list of keyboards seen before it
  g_carry.mine = mine;
  if (mine) { g_carry.own_at = GetTickCount() | 1; g_carry.tries = 0; InterlockedExchange(&mark->seat, HandleToLong(h)); }
  const LONG was = mark->lit;       // what was noted for another window says nothing about this one
  if (was && was != HandleToLong(h) && GetForegroundWindow() == h) InterlockedCompareExchange(&mark->lit, 0, was);
  if (mine && g_carry.on) InterlockedExchange(&mark->lit, HandleToLong(h));
  const bool hears = mark->wanted || trace_on() ? carry_hear(mark) : true;
  // At once: each 45 ms of waiting cost one Latin letter in the window that came to the front (measured).
  if (hears && mark->wanted && !g_carry.busy && carry_claim(mark, time | 1)) {
    trace("carry", 2, carry_switch_on(true), mine);
    g_carry.again_for = h; g_carry.again_n = 0; g_carry.again_pid = 0;
    GetWindowThreadProcessId(h, &g_carry.again_pid);
    if ((g_carry.again = SetTimer(nullptr, 0, 30, carry_again)) != 0) InterlockedIncrement(&g_refs);
  }
}
// The focus arrived in a window of this thread that is in front without Windows having said so.
static void CALLBACK carry_focus(HWINEVENTHOOK, DWORD, HWND, LONG, LONG, DWORD, DWORD time) {
  if (g_carry.busy) return;
  const HWND front = GetForegroundWindow();
  if (!front || front == g_carry.last || carry_is_list(front) || GetWindowThreadProcessId(front, nullptr) != GetCurrentThreadId()) return;
  trace("carry", 6, 0, 0);
  carry_front(nullptr, EVENT_SYSTEM_FOREGROUND, front, 0, 0, 0, time);
  g_carry.by_focus = true;
}
// ---- A program that cannot read the mark (a Store app, the Start menu's search) ----
// It runs in a container of its own and gets no share of the mark, so an English chosen in it was not known to the
// other programs, and the keyboard came back on in the next window (measured 29 Dec 2026, 4 of 4). Windows' text
// service keeps values that the programs of the desktop share: the choice is left there.
static const GUID GUID_CARRY_TOLD = {0x1593e51b, 0xaf6b, 0x455c, {0xbf, 0x54, 0x09, 0x51, 0x7e, 0x16, 0x86, 0x63}};
// For fault finding only: what the boxed program saw at its last switch (counts and yes/no, never keys).
static const GUID GUID_CARRY_NOTE = {0x1593e51d, 0xaf6b, 0x455c, {0xbf, 0x54, 0x09, 0x51, 0x7e, 0x16, 0x86, 0x63}};
static ITfCompartment *carry_told(ITfThreadMgr *tm, REFGUID which) {
  ITfThreadMgr *own = nullptr;
  if (!tm) {
    using Get = HRESULT (WINAPI *)(ITfThreadMgr **);
    static const Get get = (Get)(void *)GetProcAddress(GetModuleHandleW(L"msctf.dll"), "TF_GetThreadMgr");
    if (!get || FAILED(get(&own)) || !own) return nullptr;
    tm = own;
  }
  ITfCompartmentMgr *all = nullptr; ITfCompartment *told = nullptr;
  if (SUCCEEDED(tm->GetGlobalCompartment(&all)) && all) { all->GetCompartment(which, &told); all->Release(); }
  if (own) own->Release();
  return told;
}
// What such a program last said: 0 when nothing. False when it cannot be read from this thread.
static bool carry_heard(LONG *heard, LONG *note = nullptr) {
  *heard = 0;
  ITfCompartment *told = carry_told(nullptr, GUID_CARRY_TOLD);
  if (!told) return false;
  VARIANT v; VariantInit(&v);
  const HRESULT hr = told->GetValue(&v);
  if (hr == S_OK && v.vt == VT_I4) *heard = v.lVal;
  VariantClear(&v);
  told->Release();
  if (note) {
    *note = 0;
    if (ITfCompartment *said = carry_told(nullptr, GUID_CARRY_NOTE)) {
      if (said->GetValue(&v) == S_OK && v.vt == VT_I4) *note = v.lVal;
      VariantClear(&v);
      said->Release();
    }
  }
  return SUCCEEDED(hr);
}
// Read when a window comes to the front: a new word means the person chose another keyboard there. False when
// this thread cannot read it: then it leaves the window change to a program that can.
static bool carry_hear(CarryMark *mark) {
  LONG heard = 0, note = 0;
  if (!carry_heard(&heard, trace_on() ? &note : nullptr)) return false;
  static thread_local LONG noted = 0;
  if (note != noted) { noted = note; trace("carry", 7, note & 0xFFFF, (note >> 16) & 0xFFFF); }   // recording: what the boxed program saw
  if (!heard || heard == mark->told) return true;
  const bool was = carry_clear(mark);                               // first, so that no program sees the word as old and the choice as standing
  InterlockedExchange(&mark->told, heard);
  if (was) trace("carry", 4, 4, 0);
  return true;
}
static void CALLBACK carry_front_boxed(HWINEVENTHOOK, DWORD, HWND h, LONG, LONG, DWORD, DWORD time) {
  if (!h) return;
  g_carry.fronts_seen++; g_carry.front_at = GetTickCount() | 1;
  if (carry_is_list(h)) { g_carry.list = true; g_carry.list_at = GetTickCount() | 1; return; }
  if (g_carry.list && h == g_carry.last) { g_carry.list = false; g_carry.list_at = GetTickCount() | 1; return; }   // back from the list
  g_carry.list = false; g_carry.list_at = 0; g_carry.last = h;
  if (g_carry.key_local && (LONG)(time - g_carry.key_local) >= 0) g_carry.key_local = 0;   // the key was for something else
}
static void carry_switched_boxed(bool on, ITfThreadMgr *tm, TfClientId client) {
  if (!g_carry.keys) g_carry.keys = SetWindowsHookExW(WH_KEYBOARD, carry_key, nullptr, GetCurrentThreadId());
  if (!g_carry.hook) {
    g_carry.hook = SetWinEventHook(EVENT_SYSTEM_FOREGROUND, EVENT_SYSTEM_FOREGROUND, nullptr, carry_front_boxed, 0, 0, WINEVENT_OUTOFCONTEXT);
    const HWND front = GetForegroundWindow();
    if (front && !carry_is_list(front)) g_carry.last = front;
    g_carry.front_at = GetTickCount() | 1;                             // nothing is known of the time before
  }
  if (!tm) return;
  // Switched here by the person: the same two signs as everywhere, a switching key while this thread has the
  // focus, or Windows' list of keyboards. (The window in front belongs to another program here, the one that
  // draws the frame, so it is not compared.)
  const DWORD now = GetTickCount() | 1;                                // as the times it is compared with
  const HWND front = GetForegroundWindow();
  const bool focus = GetFocus() != nullptr;
  const bool keys = focus && g_carry.key_local && now - g_carry.key_local < 1000;
  const bool listed = g_carry.list || carry_is_list(front) || (g_carry.list_at && now - g_carry.list_at < 2000);
  // No key reaches the hook in such a program (measured 29 Dec 2026: 0 keys in 5 runs, the window reports do
  // arrive). Windows' own switch-off follows a window or a text field that has just taken the focus; the
  // person's comes while nothing of that kind has happened for a while.
  const DWORD quiet = 500;
  const DWORD since_front = g_carry.front_at ? now - g_carry.front_at : 0xFFFF, since_doc = g_carry.doc_at ? now - g_carry.doc_at : 0xFFFF;
  // Only for a switch between keyboards: a program that closes switches the keyboard off as well, and then no
  // other keyboard has taken its place.
  const int ours = carry_ours();
  const bool changed = on ? ours != 0 : ours == 0;
  // The window in front must be the one last reported: a report that is still on its way is a window change.
  const bool calm = focus && changed && front && front == g_carry.last && g_carry.front_at && since_front >= quiet && since_doc >= quiet;
  const DWORD gap = since_front < since_doc ? since_front : since_doc;
  if (ITfCompartment *said = carry_told(tm, GUID_CARRY_NOTE)) {
    VARIANT n; VariantInit(&n);
    n.vt = VT_I4;
    n.lVal = (LONG)(gap > 0xFFFF ? 0xFFFF : gap) | (calm ? 0x10000 : 0) | (ours == 0 ? 0x20000 : 0) |
             (focus ? 0x40000 : 0) | (keys ? 0x80000 : 0) | (listed ? 0x100000 : 0) | (on ? 0x200000 : 0) | (ours < 0 ? 0x400000 : 0) | (front && front == g_carry.last ? 0x800000 : 0) | ((now & 0xFF) << 24);
    said->SetValue(client, &n);
    said->Release();
  }
  if (!keys && !listed && !calm) return;
  g_carry.key_local = 0; g_carry.list = false; g_carry.list_at = 0;
  ITfCompartment *told = carry_told(tm, GUID_CARRY_TOLD);
  if (!told) return;
  // Switched off: a new word. Switched on again: the word is taken back (nothing is read as no word).
  VARIANT v; VariantInit(&v);
  v.vt = VT_I4; v.lVal = on ? 0 : (LONG)(now | 1);
  told->SetValue(client, &v);
  told->Release();
}
static void CALLBACK carry_session(HWND, UINT, UINT_PTR id, DWORD) {   // the person has just switched the keyboard on
  KillTimer(nullptr, id);
  if (id != g_carry.session) return;
  g_carry.session = 0; InterlockedDecrement(&g_refs);
  CarryMark *mark = carry_mark();
  if (!mark || !mark->wanted) return;
  LANGID language = 0;
  const int ours = carry_ours(&language);
  if (ours == 0) { carry_clear(mark); return; }                         // gone again already
  if (ours < 0) language = configured_langid();
  InterlockedExchange(&mark->language, language);
  trace("carry", 1, carry_switch_on(true), language);
}
static void CALLBACK carry_judge(HWND, UINT, UINT_PTR id, DWORD) {
  KillTimer(nullptr, id);
  if (id != g_carry.judge) return;
  g_carry.judge = 0; InterlockedDecrement(&g_refs);
  // In front without a report, and no focus report yet either. Not after a switching key: that is looked at first.
  CarryMark *mark = carry_mark();
  const LONG key = mark ? mark->key_at : 0;
  if (!(key && g_carry.off_at - (DWORD)key < 1000)) carry_focus(nullptr, 0, nullptr, 0, 0, 0, GetTickCount());
  carry_decide(true);
}
static void carry_switched(bool on, ITfThreadMgr *tm, TfClientId client) {
  CarryMark *mark = carry_mark();
  g_carry.on = on;
  if (!mark) { carry_switched_boxed(on, tm, client); return; }
  if (!g_carry.hook) {
    g_carry.hook = SetWinEventHook(EVENT_SYSTEM_FOREGROUND, EVENT_SYSTEM_FOREGROUND, nullptr, carry_front, 0, 0, WINEVENT_OUTOFCONTEXT);
    g_carry.focus = SetWinEventHook(EVENT_OBJECT_FOCUS, EVENT_OBJECT_FOCUS, nullptr, carry_focus, GetCurrentProcessId(), GetCurrentThreadId(), WINEVENT_OUTOFCONTEXT);
    const HWND front = GetForegroundWindow();
    if (front && !carry_is_list(front)) {
      g_carry.last = front; g_carry.mine = carry_is_mine(front);
      if (g_carry.mine) {
        InterlockedExchange(&mark->seat, HandleToLong(front));
        if (mark->wanted) g_carry.own_at = GetTickCount() | 1;       // carried to this window, not chosen in it
      }
    }
  }
  if (!g_carry.keys) g_carry.keys = SetWindowsHookExW(WH_KEYBOARD, carry_key, nullptr, GetCurrentThreadId());
  if (on) {
    const HWND lit = GetForegroundWindow();
    if (carry_is_mine(lit)) InterlockedExchange(&mark->lit, HandleToLong(lit));
    if (mark->wanted) return;
    // Switched on while the mark was clear: the person did it, if it happened in the window in front (or with
    // Windows' list of keyboards or the taskbar in front) and not in the moment a window came to the front.
    const HWND front = GetForegroundWindow();
    WCHAR kind[64] = {};
    if (front) GetClassNameW(front, kind, 64);
    const bool chooser = !front || carry_is_list(front) || wcscmp(kind, L"Shell_TrayWnd") == 0;
    const DWORD now = GetTickCount();
    const bool choosing = g_carry.list || (g_carry.list_at && now - g_carry.list_at < 2000);
    const bool windows = g_carry.own_at && now - g_carry.own_at < 100 && !choosing;
    if (!(carry_is_mine(front) || chooser) || windows) return;
    g_carry.mine = true;
    if (g_carry.last) InterlockedExchange(&mark->seat, HandleToLong(g_carry.last));
    // What a boxed program said before this is old: noted first, so that no program takes it for news.
    LONG heard = 0;
    if (carry_heard(&heard) && heard) InterlockedExchange(&mark->told, heard);
    if (InterlockedCompareExchange(&mark->wanted, 1, 0) != 0) return;
    InterlockedExchange(&mark->key_at, 0);                           // the key that switched it on is used up
    g_carry.list_at = 0;
    if (!g_carry.session && (g_carry.session = SetTimer(nullptr, 0, 1, carry_session)) != 0) InterlockedIncrement(&g_refs);
    return;
  }
  const HWND dark = GetForegroundWindow();
  if (carry_is_mine(dark)) {
    InterlockedExchange(&mark->dark_at, (LONG)(GetTickCount() | 1));
    InterlockedCompareExchange(&mark->lit, 0, HandleToLong(dark));
  }
  g_carry.off_at = GetTickCount() | 1;
  g_carry.off_front = dark != nullptr;                               // not behind the lock screen
  g_carry.off_mine = carry_is_mine(dark) || (g_carry.mine && (!dark || dark == g_carry.last || carry_is_list(dark)));
  WCHAR kind[64] = {};
  const HWND focus = GetFocus();
  if (focus) GetClassNameW(focus, kind, 64);
  g_carry.off_ribbon = wcscmp(kind, L"NetUIHWND") == 0 || wcscmp(kind, L"RICHEDIT60W") == 0;
  if (g_carry.judge) { KillTimer(nullptr, g_carry.judge); g_carry.judge = 0; InterlockedDecrement(&g_refs); }
  // Windows' report that the window came to the front can arrive a moment after the keyboard went off.
  const bool reported = g_carry.own_at && g_carry.off_at - g_carry.own_at < 100;
  if ((g_carry.judge = SetTimer(nullptr, 0, reported ? 1 : 30, carry_judge)) != 0) InterlockedIncrement(&g_refs);
}
static void watch_start() {
  if (g_watch.users++ == 0) {
    g_watch.hook = SetWinEventHook(EVENT_OBJECT_CREATE, EVENT_OBJECT_FOCUS, nullptr, watch_event,
                                   GetCurrentProcessId(), 0, WINEVENT_OUTOFCONTEXT);
    if (stay_here()) g_stay.front = SetWinEventHook(EVENT_SYSTEM_FOREGROUND, EVENT_SYSTEM_FOREGROUND, nullptr, stay_front, 0, 0, WINEVENT_OUTOFCONTEXT);
  }
}
static void watch_stop() {
  if (g_watch.users > 0 && --g_watch.users == 0 && g_watch.hook) {
    UnhookWinEvent(g_watch.hook); g_watch.hook = nullptr;
    if (g_stay.front) { UnhookWinEvent(g_stay.front); g_stay.front = nullptr; }
  }
}
// ---- Word: the font lock while another keyboard is switched on ----
// A font is often picked with the English keyboard on. Rohingya letters must keep their font then too, so in Word
// the watch is left running when this keyboard is switched off. Keys no longer pass through the keyboard, so the
// two things the watch needs from them are noted here: when a key was last pressed, and whether it was Undo or
// Redo. Nothing else about a key is looked at, and nothing is kept.
static bool is_word_process() {
  WCHAR path[MAX_PATH] = {};
  const DWORD n = GetModuleFileNameW(nullptr, path, MAX_PATH);
  const WCHAR *name = path + n;
  while (name > path && name[-1] != L'\\' && name[-1] != L'/') name--;
  return n > 0 && n < MAX_PATH && _wcsicmp(name, L"WINWORD.EXE") == 0;
}
static LRESULT CALLBACK lock_key(int code, WPARAM vk, LPARAM info) {
  if (code == HC_ACTION && !(info & 0x80000000)) {       // a key going down
    g_last_key = GetTickCount();
    switch (vk) {
      case VK_SHIFT: case VK_CONTROL: case VK_MENU: case VK_LWIN: case VK_RWIN: case VK_CAPITAL: break;
      default: {
        const HWND page = is_word_document(GetFocus()) ? GetFocus() : nullptr;
        const bool ctrl = down(VK_CONTROL), alt = down(VK_MENU), shift = down(VK_SHIFT);
        // A stretch marked a moment ago may have been left selected by the Undo button: the cursor is put after
        // it before a key that writes, as it is with this keyboard on, so that the key does not replace it.
        if (g_repair.fresh) {
          g_repair.fresh = false;
          const bool writes = vk == VK_SPACE || vk == VK_RETURN || vk == VK_PACKET || (vk >= '0' && vk <= '9') || (vk >= 'A' && vk <= 'Z') ||
                              (vk >= VK_NUMPAD0 && vk <= VK_DIVIDE) || (vk >= VK_OEM_1 && vk <= VK_OEM_102);
          if (writes && ctrl == alt && page) word_cursor_before_key(page);     // plain, or AltGr
        }
        const bool undo = (vk == 'Z' && ctrl && !alt && !shift) || (vk == VK_BACK && alt && !ctrl && !shift);
        const bool redo = (vk == 'Y' && ctrl && !alt) || (vk == VK_BACK && alt && !ctrl && shift);
        // Keys that change no text and no formatting leave everything as it is, also a wait after Undo.
        const bool still = (ctrl && !alt && (vk == 'C' || vk == 'S' || vk == 'A' || vk == 'F' || vk == 'P' || vk == VK_INSERT)) ||
                           ((ctrl || alt) && !(alt && shift) && vk >= VK_PRIOR && vk <= VK_DOWN);
        if (still) break;
        g_fonts_held = undo || redo;
        if (!page || !auto_direction_on()) break;
        // Rohingya pasted while another keyboard is on is Rohingya all the same: its lines are looked at as they
        // are with this keyboard on (measured 29 Dec 2026: left in the fallback font and unmarked). A step back
        // from that is tidied the same way.
        const bool paste = (vk == 'V' && ctrl && !alt) || (vk == VK_INSERT && shift && !ctrl);
        if (paste) word_after_command(page);
        else if (undo) word_after_undo(page);
        // A shortcut (Ctrl+Alt+1 for Heading 1 ...) can put Word's fallback font on Rohingya letters, and what it
        // changes is reported within the time in which keys are not answered (measured 29 Dec 2026: left
        // unrepaired with the keyboard switched off). So a look is made when the key has had its effect.
        if (!g_fonts_held && (ctrl || alt)) {
          if (g_watch.timer) { KillTimer(nullptr, g_watch.timer); g_watch.timer = 0; InterlockedDecrement(&g_refs); }
          g_watch.target = page; g_watch.late = false; g_watch.owed = true;
          if ((g_watch.timer = SetTimer(nullptr, 0, 450, watch_timer)) != 0) InterlockedIncrement(&g_refs);
        }
      }
    }
  }
  return CallNextHookEx(nullptr, code, vk, info);
}
// After a pick in Word's own font box the Enter key leaves the selected text alone and starts a new line after it;
// after a pick in the keyboard's own box Word would replace the text with the new line (measured 28 Dec 2026). So
// the first key after such a pick, if it is Enter and the same text is still selected, finds the cursor already
// put at the end of that text. The key itself goes on to Word untouched. Any other key or button ends this.
static void pick_own_next(const MSG *m) {
  if (m->message == WM_KEYDOWN || m->message == WM_SYSKEYDOWN)
    switch (m->wParam) { case VK_SHIFT: case VK_CONTROL: case VK_MENU: case VK_LWIN: case VK_RWIN: case VK_CAPITAL: return; }
  if ((m->message == WM_KEYDOWN || m->message == WM_SYSKEYDOWN) && !is_word_document(m->hwnd)) return;   // a key still in the box
  g_pick.own = false;
  if (m->message != WM_KEYDOWN || m->wParam != VK_RETURN || down(VK_CONTROL) || down(VK_MENU) || !is_word_document(m->hwnd)) return;
  IDispatch *window = word_window(m->hwnd);
  IDispatch *sel = word_selection(window);
  long story = 0, start = 0, end = 0;
  bool moved = false;
  if (word_selection_place(sel, story, start, end) && story == g_pick.own_story && start == g_pick.own_start &&
      end == g_pick.own_end && end > start) {
    // Ordinary selected text only. Where it ends with the end of its paragraph or of a table cell, the cursor goes
    // in front of that mark: after it, it would stand in the next paragraph or cell.
    VARIANT type; VariantInit(&type);
    const bool plain = SUCCEEDED(disp_call(sel, L"Type", DISPATCH_PROPERTYGET, &type)) && type.vt == VT_I4 && type.lVal == 2;   // wdSelectionNormal
    VariantClear(&type);
    IDispatch *last = plain ? disp_get(sel, L"Range") : nullptr;
    std::wstring mark;
    if (last && disp_put_long(last, L"Start", end - 1) && disp_get_str(last, L"Text", mark)) {
      const bool closes = !mark.empty() && (mark[0] == L'\r' || mark[0] == L'\a');
      if (!closes || disp_put_long(sel, L"End", end - 1)) {
        VARIANT to_end; VariantInit(&to_end); to_end.vt = VT_I4; to_end.lVal = 0;      // wdCollapseEnd
        moved = SUCCEEDED(disp_call(sel, L"Collapse", DISPATCH_METHOD, nullptr, &to_end));
      }
    }
    if (last) last->Release();
  }
  trace("pick", 6, moved, 0);
  if (sel) sel->Release();
  if (window) window->Release();
}
// Word's own windows are watched for one thing: a font being picked (see pick_made and pick_typed; text is read
// only from a box that is part of a combo box, and only its name as a font is looked at). While a pick is being
// followed, the next key or mouse button going down ends that first. With recording switched on it is also noted
// which window gets the pick. No other key is looked at, and nothing typed into a document is read.
static thread_local HHOOK g_pick_seen = nullptr;
static LRESULT CALLBACK pick_seen(int code, WPARAM taken, LPARAM info) {
  MSG *m = (MSG *)info;
  if (code == HC_ACTION && taken == PM_REMOVE && m) {
    if (m->message == WM_KEYDOWN || m->message == WM_KEYUP || m->message == WM_SYSKEYDOWN || m->message == WM_SYSKEYUP) stay_key(m);
    bool press = false;
    switch (m->message) {
      case WM_KEYDOWN: case WM_SYSKEYDOWN: case WM_LBUTTONDOWN: case WM_LBUTTONDBLCLK: case WM_RBUTTONDOWN:
      case WM_MBUTTONDOWN: case WM_XBUTTONDOWN: case WM_NCLBUTTONDOWN: case WM_NCLBUTTONDBLCLK: case WM_NCRBUTTONDOWN:
      case WM_NCMBUTTONDOWN: case WM_NCXBUTTONDOWN: case 0x0246 /* WM_POINTERDOWN */: case 0x0242 /* WM_NCPOINTERDOWN */: press = true;
    }
    if (press && g_pick.timer) pick_look(true);
    if (press && g_pick.own) pick_own_next(m);
    if (!is_word_document(m->hwnd)) {
      if (m->message == WM_LBUTTONDOWN || m->message == WM_LBUTTONDBLCLK) pick_press(m);
      else if ((m->message == WM_KEYDOWN && m->wParam == VK_RETURN) || m->message == WM_LBUTTONUP) {
        const bool box = class_is(m->hwnd, L"RICHEDIT60W"), list = class_is(m->hwnd, L"NetUIHWND");
        trace("pick", m->message == WM_KEYDOWN ? 1 : 2, box ? 1 : list ? 2 : 0, (long)m->time);
        if (m->message == WM_LBUTTONUP) pick_made(m);
        else if (box && !(m->lParam & (1 << 30))) pick_typed(m);      // not the repeats of a key held down
      }
    }
  }
  return CallNextHookEx(nullptr, code, taken, info);
}
static void pick_start() {
  if (!is_word_process()) return;
  if (!g_pick.doc && is_word_document(GetFocus())) g_pick.doc = GetFocus();
  if (g_pick_seen) return;
  HMODULE self = nullptr;                // the hook points into this file: it stays loaded for good
  if (!GetModuleHandleExW(GET_MODULE_HANDLE_EX_FLAG_PIN | GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS, (LPCWSTR)&g_refs, &self)) return;
  if ((g_pick_seen = SetWindowsHookExW(WH_GETMESSAGE, pick_seen, nullptr, GetCurrentThreadId())) != nullptr &&
      InterlockedExchange(&g_lock_pinned, 1) == 0) InterlockedIncrement(&g_refs);   // the hook points into this file
}
// Switched off: true when the watch was left running (Word), false when the caller has to stop it.
static bool lock_keep() {
  if (!is_word_process() || !g_watch.hook) return false;
  if (!g_lock.keys) g_lock.keys = SetWindowsHookExW(WH_KEYBOARD, lock_key, nullptr, GetCurrentThreadId());
  if (!g_lock.keys) return false;
  if (InterlockedExchange(&g_lock_pinned, 1) == 0) InterlockedIncrement(&g_refs);   // the hooks point into this file: it stays loaded
  g_lock.kept = true;
  return true;
}
// Switched on: true when the watch left running is taken over, false when the caller has to start one.
static bool lock_take() {
  if (!g_lock.kept) return false;
  if (g_lock.keys) { UnhookWindowsHookEx(g_lock.keys); g_lock.keys = nullptr; }
  g_lock.kept = false;
  return true;
}
// ---- Microsoft PowerPoint: paragraph direction through its object model ----
// PowerPoint keeps a new paragraph left to right and left aligned for Rohingya, so two words stood left to right
// (run 28's pictures, 1 Jan 2027). Its document window gives its object model the same way Word's does
// (AccessibleObjectFromWindow, OBJID_NATIVEOM; the window class is mdiClass since PowerPoint 2016, paneClassDC
// before). When the first Rohingya letter is typed into an empty paragraph of PowerPoint's text, that paragraph is set
// right to left, as PowerPoint's own right-to-left button does, and a left-aligned paragraph becomes right aligned
// (centred or justified stays). No character is added to the text. A paragraph that holds anything, an English line
// included, is never touched; any failure leaves the paragraph as it was. Only in POWERPNT.EXE.
static bool in_powerpoint() {
  static int known = -1;
  if (known < 0) {
    WCHAR path[MAX_PATH] = {};
    const DWORD n = GetModuleFileNameW(nullptr, path, MAX_PATH);
    const WCHAR *name = path;
    for (DWORD i = 0; i < n && i < MAX_PATH; i++) if (path[i] == L'\\') name = path + i + 1;
    known = n && n < MAX_PATH && !_wcsicmp(name, L"POWERPNT.EXE");
  }
  return known == 1;
}
static bool is_powerpoint_pane(HWND h) {
  WCHAR c[16] = {};
  return h && GetClassNameW(h, c, 15) && (wcscmp(c, L"mdiClass") == 0 || wcscmp(c, L"paneClassDC") == 0);
}
static BOOL CALLBACK find_powerpoint_pane(HWND w, LPARAM found) {
  if (!is_powerpoint_pane(w) || !IsWindowVisible(w)) return TRUE;
  *(HWND *)found = w;
  return FALSE;
}
static HWND powerpoint_pane(HWND h) {   // the document window of the PowerPoint window that holds h
  if (!h || !in_powerpoint()) return nullptr;
  HWND root = GetAncestor(h, GA_ROOT);
  WCHAR c[32] = {};
  if (!root || !GetClassNameW(root, c, 31) || wcscmp(c, L"PPTFrameClass") != 0) return nullptr;   // not a dialog
  if (is_powerpoint_pane(h)) return h;
  HWND found = nullptr;
  EnumChildWindows(root, find_powerpoint_pane, (LPARAM)&found);
  return found;
}
static bool powerpoint_set_direction(HWND h) {
  HWND pane = powerpoint_pane(h);
  IDispatch *window = pane ? native_object(pane) : nullptr;
  IDispatch *sel = window ? disp_get(window, L"Selection") : nullptr;
  IDispatch *caret = nullptr, *frame = nullptr, *all = nullptr, *para = nullptr, *pf = nullptr;
  IDispatch *shapes = nullptr, *shape = nullptr, *frame2 = nullptr;
  bool done = false;
  long type = 0, start = 0, length = -1, step = 0;   // step: how far it got, for the recorder
  if (sel && ++step && disp_get_long(sel, L"Type", type) && type == 3 && ++step &&      // ppSelectionText
      (caret = disp_get(sel, L"TextRange")) && disp_get_long(caret, L"Start", start) &&
      disp_get_long(caret, L"Length", length) && length == 0 && ++step) {              // a cursor, nothing selected
    // The whole text the cursor stands in: through the cursor's text frame, or else the selected shape's.
    if ((frame = disp_get(caret, L"Parent"))) all = disp_get(frame, L"TextRange");
    if (!all) {
      VARIANT one; VariantInit(&one); one.vt = VT_I4; one.lVal = 1;
      if ((shapes = disp_get(sel, L"ShapeRange")) && (shape = disp_get(shapes, L"Item", &one)) &&
          (frame2 = disp_get(shape, L"TextFrame")))
        all = disp_get(frame2, L"TextRange");
    }
    std::wstring text;
    const long at = start - 1;                                                       // Start counts from 1
    if (all && ++step && disp_get_str(all, L"Text", text) && at >= 0 && at <= (long)text.size() && ++step) {
      const bool empty = (at == 0 || text[at - 1] == L'\r') && (at == (long)text.size() || text[at] == L'\r');
      long k = 1;
      for (long i = 0; i < at; i++) if (text[i] == L'\r') k++;
      VARIANT n; VariantInit(&n); n.vt = VT_I4; n.lVal = k;
      long dir = 0, align = 0;
      if (empty && ++step && (para = disp_get(all, L"Paragraphs", &n)) && (pf = disp_get(para, L"ParagraphFormat")) &&
          disp_get_long(pf, L"TextDirection", dir) && ++step && dir != 2) {           // ppDirectionRightToLeft = 2
        done = disp_put_long(pf, L"TextDirection", 2);
        if (done && disp_get_long(pf, L"Alignment", align) && align == 1) disp_put_long(pf, L"Alignment", 3);   // left -> right
      }
    }
  }
  trace("pp-dir", step, start, done ? 1 : 0);
  for (IDispatch *d : {pf, para, all, frame2, shape, shapes, frame, caret, sel, window}) if (d) d->Release();
  return done;
}
// Edit and RichEdit boxes (Notepad, WordPad, many dialogs): set the direction through the box itself, the way the box's
// own Ctrl+Right Shift does, so it works without any right-to-left language in Windows. Called only on an empty line.
static bool box_set_direction(HWND h, bool rtl) {
  WCHAR c[64] = {}; if (!h || !GetClassNameW(h, c, 63)) return false;
  for (WCHAR *q = c; *q; q++) *q = (WCHAR)towlower(*q);
  if (wcsstr(c, L"richedit")) {
    PARAFORMAT2 pf = {}; pf.cbSize = sizeof pf;
    pf.dwMask = PFM_RTLPARA | PFM_ALIGNMENT;
    pf.wEffects = rtl ? PFE_RTLPARA : 0;
    pf.wAlignment = rtl ? PFA_RIGHT : PFA_LEFT;
    BIDIOPTIONS bo = {}; bo.cbSize = sizeof bo;
    SendMessageW(h, EM_GETBIDIOPTIONS, 0, (LPARAM)&bo);
    bool done = SendMessageW(h, EM_SETPARAFORMAT, 0, (LPARAM)&pf) != 0;
    // Setting the paragraph format can switch off the box's own direction-from-text options; put them back as they were.
    bo.wMask = BOM_CONTEXTREADING | BOM_CONTEXTALIGNMENT;
    SendMessageW(h, EM_SETBIDIOPTIONS, 0, (LPARAM)&bo);
    return done;
  }
  if (wcscmp(c, L"edit") == 0) {
    LONG_PTR ex = GetWindowLongPtrW(h, GWL_EXSTYLE);
    LONG_PTR want = rtl ? (ex | WS_EX_RTLREADING | WS_EX_RIGHT) : (ex & ~(LONG_PTR)(WS_EX_RTLREADING | WS_EX_RIGHT));
    if (want != ex) { SetWindowLongPtrW(h, GWL_EXSTYLE, want); InvalidateRect(h, nullptr, TRUE); }
    return true;
  }
  return false;
}
// Waits (up to 2 seconds) until the switching keys (Win+Space, Alt+Shift ...) are let go, then sets the direction.
static void CALLBACK dir_timer(HWND, UINT, UINT_PTR id, DWORD) {
  // Also while a letter is still on its way to the program: its cursor is left alone until it has arrived.
  if ((any_modifier_down() || g_keys_waiting > 0) && GetTickCount() < g_dir.until) return;
  KillTimer(nullptr, id); g_dir.timer = 0;
  // Checked again here: while the switch is still going on, Windows may report the previous language.
  if (!any_modifier_down() && g_dir.target && GetFocus() == g_dir.target) {
    if (is_word_document(g_dir.target)) word_set_direction(g_dir.target, g_dir.rtl);   // Word: its own command only
    else box_set_direction(g_dir.target, g_dir.rtl);                                    // Edit and RichEdit boxes
  }
  g_dir.target = nullptr;
  InterlockedDecrement(&g_refs);       // the DLL may be unloaded again
}
static void dir_schedule(HWND target, bool rtl) {
  // Only where the program has a command of its own for it. Ctrl+Shift was pressed for the person in every other
  // program once: a letter typed in that moment reached the program as Ctrl+Shift+letter, a command, and was not
  // written (measured 29 Dec 2026). The keyboard presses no keys for this any more.
  if (!target || (!is_word_document(target) && (box_kind(target) == BOX_OTHER || box_is_secret(target)))) return;
  g_dir.target = target; g_dir.rtl = rtl; g_dir.until = GetTickCount() + 2000;
  if (!g_dir.timer) {
    g_dir.timer = SetTimer(nullptr, 0, 30, dir_timer);
    if (g_dir.timer) InterlockedIncrement(&g_refs);   // keeps the DLL loaded until the timer has run
  }
}
// Switched on (rtl) or off (to English): an empty line is turned, where the program has a command for it.
static void dir_switched(bool rtl) {
  if (!auto_direction_on()) return;
  HWND h = GetFocus(); if (!h) return;
  // Word: its object model tells whether the paragraph is empty, so no reading through TSF is needed. This also works
  // while the keyboard is being switched off, when Word does not allow TSF reads.
  if (is_word_document(h)) { dir_schedule(h, rtl); return; }
  switch (box_kind(h)) {
    case BOX_PLAIN: if (GetWindowTextLengthW(h) == 0) dir_schedule(h, rtl); return;
    case BOX_RICH: if (rich_line_empty(h)) dir_schedule(h, rtl); return;
    default: return;                                     // no command of its own for it: left as it is
  }
}
static bool is_line_end(WCHAR c) { return c == L'\r' || c == L'\n' || c == 0x0B || c == 0x0C || c == 0x07 || c == 0x2028 || c == 0x2029; }
// Backspace just after a tone mark takes away the mark alone and keeps the letter under it.
// Word, left to itself, removes a Rohingya letter together with its mark (seen 23 Dec 2026). Only in
// Word: a browser does not take the change from the keyboard and the key was lost there.
class MarkBackspace final : public ITfEditSession {
  LONG refs = 1; ITfContext *ctx; bool act;
public:
  bool mark = false;        // the cursor stands just after a tone mark, with nothing selected
  bool pp = false;          // PowerPoint: the cursor stands just after a space and the mark put in behind it
  MarkBackspace(ITfContext *c, bool a, bool p = false) : ctx(c), act(a), pp(p) { ctx->AddRef(); InterlockedIncrement(&g_refs); }
  ~MarkBackspace() { ctx->Release(); InterlockedDecrement(&g_refs); }
  STDMETHODIMP QueryInterface(REFIID riid, void **pp) override {
    if (riid == IID_IUnknown || riid == IID_ITfEditSession) { *pp = this; AddRef(); return S_OK; }
    *pp = nullptr; return E_NOINTERFACE;
  }
  STDMETHODIMP_(ULONG) AddRef() override { return InterlockedIncrement(&refs); }
  STDMETHODIMP_(ULONG) Release() override { LONG n = InterlockedDecrement(&refs); if (!n) delete this; return n; }
  STDMETHODIMP DoEditSession(TfEditCookie ec) override {
    TF_SELECTION sel; ULONG got = 0;
    if (FAILED(ctx->GetSelection(ec, TF_DEFAULT_SELECTION, 1, &sel, &got)) || got != 1) return E_FAIL;
    BOOL caret = FALSE; ITfRange *r = nullptr;
    if (SUCCEEDED(sel.range->IsEmpty(ec, &caret)) && caret && SUCCEEDED(sel.range->Clone(&r))) {
      LONG moved = 0; WCHAR buf[4]; ULONG n = 0;
      if (SUCCEEDED(r->ShiftStart(ec, -2, &moved, nullptr)) && moved == -2 &&
          SUCCEEDED(r->GetText(ec, 0, buf, 2, &n)) && n == 2 &&
          (pp ? (buf[0] == L' ' && buf[1] == (WCHAR)0x200F) : wordtext::trailing_tone_marks(std::wstring(buf, 2)) == 1)) {
        mark = !act || SUCCEEDED(r->SetText(ec, 0, L"", 0));
      }
      r->Release();
    }
    sel.range->Release();
    return S_OK;
  }
};
// True when Backspace belongs to the keyboard: the cursor is just after a tone mark. With `act` the mark is removed.
static bool mark_backspace(ITfContext *ctx, TfClientId cid, bool act, bool pp = false) {
  if (!ctx) return false;
  MarkBackspace *mb = new (std::nothrow) MarkBackspace(ctx, act, pp);
  if (!mb) return false;
  HRESULT hr = E_FAIL;
  bool ok = SUCCEEDED(ctx->RequestEditSession(cid, mb, TF_ES_SYNC | (act ? TF_ES_READWRITE : TF_ES_READ), &hr)) &&
            SUCCEEDED(hr) && mb->mark;
  mb->Release();
  return ok;
}

// ---- The text service ----
// ---- Reports of text changes --------------------------------------------------------------------------------------
// The text framework tells a keyboard about every change a program makes to its text or cursor, whatever caused it:
// typing, a paste, Undo, a style chosen with the mouse. This class listens to those reports for the text that has the
// focus. For now it only records what each program sends, so that the repairs in Word can be moved from watching keys
// to these reports once it is known what Word reports for a paste, an Undo and a style.
// The recorder exists only in a fault-finding build (compiled with RLI_RECORDER). There it is off unless a file named
// "trace-on" exists in %LOCALAPPDATA%\RLI Rohingya Phonetic, and it writes times and counts to "trace.txt" beside
// it, never any text. A release build holds no recorder: it looks for no such file and writes nothing.
static std::wstring trace_file() {
#ifdef RLI_RECORDER
  WCHAR dir[MAX_PATH] = {};
  DWORD n = GetEnvironmentVariableW(L"LOCALAPPDATA", dir, MAX_PATH);
  if (!n || n >= MAX_PATH) return {};
  std::wstring base = std::wstring(dir) + L"\\RLI Rohingya Phonetic\\";
  return GetFileAttributesW((base + L"trace-on").c_str()) != INVALID_FILE_ATTRIBUTES ? base + L"trace.txt" : std::wstring();
#else
  return {};
#endif
}
static bool trace_path(std::wstring &file) {
  static const std::wstring path = trace_file();   // looked up once; empty = recording is off
  file = path;
  return !path.empty();
}
static bool trace_on() { std::wstring file; return trace_path(file); }
static void trace(const char *what, long a, long b, long c) {
  std::wstring file;
  if (!trace_path(file)) return;
  WCHAR cls[32] = {};
  GetClassNameW(GetFocus(), cls, 31);
  char line[256];
  int n = wsprintfA(line, "%lu %s %ld %ld %ld %ls pid=%lu b=%hs\r\n", GetTickCount(), what, a, b, c, cls, GetCurrentProcessId(), __TIME__);
  HANDLE h = CreateFileW(file.c_str(), FILE_APPEND_DATA, FILE_SHARE_READ | FILE_SHARE_WRITE, nullptr, OPEN_ALWAYS,
                         FILE_ATTRIBUTE_NORMAL, nullptr);
  if (h == INVALID_HANDLE_VALUE) return;
  LARGE_INTEGER size = {};
  DWORD done = 0;
  if (GetFileSizeEx(h, &size) && size.QuadPart < (1 << 20)) WriteFile(h, line, (DWORD)n, &done, nullptr);   // never past 1 MB
  CloseHandle(h);
}
class ChangeWatch final : public ITfThreadMgrEventSink, public ITfTextEditSink {
  LONG refs = 1;
  ITfThreadMgr *tm = nullptr;
  DWORD tm_cookie = TF_INVALID_COOKIE;
  ITfContext *ctx = nullptr;          // the text being listened to
  DWORD ctx_cookie = TF_INVALID_COOKIE;
  void follow(ITfDocumentMgr *dm) {
    if (ctx) {
      ITfSource *src = nullptr;
      if (SUCCEEDED(ctx->QueryInterface(IID_ITfSource, (void **)&src))) { src->UnadviseSink(ctx_cookie); src->Release(); }
      ctx->Release(); ctx = nullptr; ctx_cookie = TF_INVALID_COOKIE;
    }
    ITfContext *top = nullptr;
    if (!dm || FAILED(dm->GetTop(&top)) || !top) return;
    ITfSource *src = nullptr;
    if (SUCCEEDED(top->QueryInterface(IID_ITfSource, (void **)&src))) {
      if (SUCCEEDED(src->AdviseSink(IID_ITfTextEditSink, static_cast<ITfTextEditSink *>(this), &ctx_cookie))) { ctx = top; top = nullptr; }
      src->Release();
    }
    if (top) top->Release();
  }
  // The row goes with the text it was made for: from a text box to a password box of one browser window, the window
  // keeps the focus and only the text changes.
  static void row_leaves(ITfDocumentMgr *now) {
    if (!g_row || !g_row->visible()) return;
    ITfContext *top = nullptr;
    if (now) now->GetTop(&top);
    if (top != g_row->in) sug_hide(*g_row);
    if (top) top->Release();
  }
  void follow_focus() {
    ITfDocumentMgr *dm = nullptr;
    if (tm && SUCCEEDED(tm->GetFocus(&dm)) && dm) { follow(dm); row_leaves(dm); dm->Release(); }
    else { follow(nullptr); row_leaves(nullptr); }
  }
public:
  STDMETHODIMP QueryInterface(REFIID riid, void **pp) override {
    if (!pp) return E_POINTER;
    if (IsEqualIID(riid, IID_IUnknown) || IsEqualIID(riid, IID_ITfThreadMgrEventSink)) *pp = static_cast<ITfThreadMgrEventSink *>(this);
    else if (IsEqualIID(riid, IID_ITfTextEditSink)) *pp = static_cast<ITfTextEditSink *>(this);
    else { *pp = nullptr; return E_NOINTERFACE; }
    AddRef(); return S_OK;
  }
  STDMETHODIMP_(ULONG) AddRef() override { return InterlockedIncrement(&refs); }
  STDMETHODIMP_(ULONG) Release() override { LONG r = InterlockedDecrement(&refs); if (!r) delete this; return r; }
  ChangeWatch() { InterlockedIncrement(&g_refs); }      // the DLL stays loaded while a program may still call this
  ~ChangeWatch() { InterlockedDecrement(&g_refs); }
  void start(ITfThreadMgr *t) {
    tm = t; tm->AddRef();
    ITfSource *src = nullptr;
    if (SUCCEEDED(tm->QueryInterface(IID_ITfSource, (void **)&src))) {
      if (FAILED(src->AdviseSink(IID_ITfThreadMgrEventSink, static_cast<ITfThreadMgrEventSink *>(this), &tm_cookie))) tm_cookie = TF_INVALID_COOKIE;
      src->Release();
    }
    follow_focus();
  }
  void stop() {
    follow(nullptr);
    if (!tm) return;
    ITfSource *src = nullptr;
    if (tm_cookie != TF_INVALID_COOKIE && SUCCEEDED(tm->QueryInterface(IID_ITfSource, (void **)&src))) { src->UnadviseSink(tm_cookie); src->Release(); }
    tm_cookie = TF_INVALID_COOKIE;
    tm->Release(); tm = nullptr;
  }
  STDMETHODIMP OnInitDocumentMgr(ITfDocumentMgr *) override { return S_OK; }
  STDMETHODIMP OnUninitDocumentMgr(ITfDocumentMgr *) override { return S_OK; }
  STDMETHODIMP OnSetFocus(ITfDocumentMgr *now, ITfDocumentMgr *) override { InterlockedIncrement(&g_text_moves); g_carry.doc_at = GetTickCount() | 1; follow(now); row_leaves(now); if (g_row) g_row->typed.clear(); trace("focus", now != nullptr, 0, 0); return S_OK; }
  STDMETHODIMP OnPushContext(ITfContext *) override { InterlockedIncrement(&g_text_moves); follow_focus(); return S_OK; }
  STDMETHODIMP OnPopContext(ITfContext *gone) override { InterlockedIncrement(&g_text_moves); if (g_row && g_row->visible() && gone == g_row->in) sug_hide(*g_row); if (gone == ctx) follow(nullptr); return S_OK; }   // it is still on top while this is called
  // One report: did the cursor move, how many stretches of text changed, and how long after the last key.
  STDMETHODIMP OnEndEdit(ITfContext *in, TfEditCookie ec, ITfEditRecord *record) override {
    std::wstring file;
    if (!record) return S_OK;
    BOOL moved = FALSE;
    record->GetSelectionStatus(&moved);
    if (moved && g_row && GetTickCount() - g_last_key > 300) {   // the cursor was moved with the mouse
      InterlockedIncrement(&g_text_moves);
      g_row->typed.clear();
      if (g_row->visible()) sug_hide(*g_row);                    // the row belonged to the word left behind
    }
    if (!trace_path(file)) return S_OK;
    // Nothing is noted for a password: one line per letter would give away how long it is.
    if (box_is_secret(GetFocus()) || (in && (passwordbox::keyboard_off(in) || passwordbox::scope_is_secret(in, ec)))) return S_OK;
    long stretches = 0;
    IEnumTfRanges *ranges = nullptr;
    if (SUCCEEDED(record->GetTextAndPropertyUpdates(TF_GTP_INCL_TEXT, nullptr, 0, &ranges)) && ranges) {
      ITfRange *r = nullptr; ULONG got = 0;
      while (ranges->Next(1, &r, &got) == S_OK && got) { stretches++; r->Release(); r = nullptr; }
      ranges->Release();
    }
    trace("edit", moved, stretches, (long)(GetTickCount() - g_last_key));
    return S_OK;
  }
};
class TextService final : public ITfTextInputProcessorEx_, public ITfKeyEventSink {
  ChangeWatch *changes = nullptr;      // listens to what the program reports about its text
  LONG refs = 1;
  ITfThreadMgr *tm = nullptr;
  TfClientId cid = TF_CLIENTID_NULL;
  ITfContext *last = nullptr;          // where the suggestions were shown (for a click)
  Suggestions sug;
  HWND dir_checked = nullptr;          // window whose current line was already given its direction
  std::vector<BoxFont> box_fonts;      // plain text boxes this keyboard has given RLI Sans
  WPARAM passed_key = 0;               // the key last dealt with when the program only asked about it
  DWORD passed_at = 0;
  bool paste_claimed = false;          // this press is a paste the keyboard carries out itself
  bool paste_done = false;             // ... and it has been carried out
  bool paste_to_word = false;          // the next Ctrl+V is one handed back to Word
  DWORD paste_to_word_at = 0;
  bool paste_asked = false;            // a Ctrl+V press already answered (programs may ask twice about one press)
  LONG paste_asked_time = 0;
  WPARAM asked_key = 0;                // the press the program last asked about
  WPARAM line_end_key = 0;             // Enter or Tab taken in Word or LibreOffice and handed back behind its Sakin
  LONG line_end_time = 0;              // the time of that press
  bool line_end_due = false;           // the handed-back key has not come by yet
  static const LPARAM HANDED_BACK = 0x007F0000;   // not a scan code of ordinary keyboards
  static bool marked_as_handed_back(LPARAM key) { return (key & 0x00FF0000) == HANDED_BACK; }
  // The key handed back: let through once, untouched. A program may ask about it and then hand it over as well.
  bool line_end_again(WPARAM vk, LPARAM key, bool handed_over = false) {
    if (!line_end_key || vk != line_end_key || !marked_as_handed_back(key)) return false;
    if (handed_over) { line_end_due = false; return true; }
    if (!line_end_due && GetMessageTime() != line_end_again_time) return false;
    line_end_due = false; line_end_again_time = GetMessageTime();
    return true;
  }
  LONG line_end_again_time = 0;
  bool line_end_same(WPARAM vk, LPARAM key) const {
    return line_end_due && line_end_key && vk == line_end_key && !marked_as_handed_back(key) && GetMessageTime() == line_end_time;
  }
  LONG asked_time = 0;
  long long dir_para = -1;             // Word: which part of the document and where that paragraph starts
public:
  TextService() { InterlockedIncrement(&g_refs); }
  ~TextService() {
    if (g_row == &sug) g_row = nullptr;
    if (sug.wnd) {
      // The row may outlive this object for a moment: it must no longer reach it.
      SetWindowLongPtrW(sug.wnd, 0, 0); SetWindowLongPtrW(sug.wnd, sizeof(LONG_PTR), 0);
      // Only the thread that made a window can destroy it. When the app releases the keyboard from another thread,
      // the window's own thread closes it.
      if (GetWindowThreadProcessId(sug.wnd, nullptr) == GetCurrentThreadId()) DestroyWindow(sug.wnd);
      else PostMessageW(sug.wnd, WM_CLOSE, 0, 0);
    }
    if (sug.font) DeleteObject(sug.font);
    if (last) last->Release();
    if (changes) { changes->stop(); changes->Release(); }
    InterlockedDecrement(&g_refs);
  }
  STDMETHODIMP QueryInterface(REFIID riid, void **pp) override {
    if (riid == IID_IUnknown || riid == IID_ITfTextInputProcessor || riid == IID_ITfTextInputProcessorEx_)
      *pp = static_cast<ITfTextInputProcessorEx_ *>(this);
    else if (riid == IID_ITfKeyEventSink) *pp = static_cast<ITfKeyEventSink *>(this);
    else { *pp = nullptr; return E_NOINTERFACE; }
    AddRef(); return S_OK;
  }
  STDMETHODIMP_(ULONG) AddRef() override { return InterlockedIncrement(&refs); }
  STDMETHODIMP_(ULONG) Release() override { LONG n = InterlockedDecrement(&refs); if (!n) delete this; return n; }

  STDMETHODIMP Activate(ITfThreadMgr *t, TfClientId id) override { return ActivateEx(t, id, 0); }
  STDMETHODIMP ActivateEx(ITfThreadMgr *t, TfClientId id, DWORD) override {
    trace("keyboard", 1, 0, 0);        // recording: switched on in this window
    stay_switched(true);
    const CarryMark *mark = carry_mark();
    const bool carried = mark && mark->wanted && g_carry.off_at && GetTickCount() - g_carry.off_at < 500;
    carry_switched(true, t, id);
    // Once the keyboard has been switched on in a program, this DLL stays in that program until it closes. Windows'
    // text services and the program can still hold a window, a timer or an object of the keyboard after it is
    // switched off; unloading the file under them crashed the Search box (22 and 23 Dec 2026).
    static bool pinned = false;
    if (!pinned) {
      HMODULE self = nullptr;
      pinned = GetModuleHandleExW(GET_MODULE_HANDLE_EX_FLAG_PIN | GET_MODULE_HANDLE_EX_FLAG_FROM_ADDRESS,
                                  (LPCWSTR)&g_refs, &self) != 0;
    }
    tm = t; tm->AddRef(); cid = id; dir_checked = nullptr; kind = passwordbox::Answer();
    ITfKeystrokeMgr *km = nullptr;
    if (SUCCEEDED(tm->QueryInterface(IID_ITfKeystrokeMgr, (void **)&km))) {
      km->AdviseKeyEventSink(cid, static_cast<ITfKeyEventSink *>(this), TRUE);
      alt_keys(km, true);
      km->Release();
    }
    if (!lock_take()) watch_start();
    pick_start();
    g_row = &sug; sug.off = false;
    if (!changes) changes = new (std::nothrow) ChangeWatch();
    if (changes) changes->start(tm);
    // Switched off by Windows a moment ago and on again now: the line is as it was, a turn not yet made is dropped.
    if (carried && g_dir.timer && !g_dir.rtl) { KillTimer(nullptr, g_dir.timer); g_dir.timer = 0; g_dir.target = nullptr; InterlockedDecrement(&g_refs); }
    else dir_switched(true);
    return S_OK;
  }
  STDMETHODIMP Deactivate() override {
    trace("keyboard", 0, 0, 0);        // recording: switched off in this window
    g_keyboard_offs++;
    stay_switched(false);
    carry_switched(false, tm, cid);
    sug_hide(sug);
    if (g_row == &sug) g_row = nullptr;
    sug.off = true; sug.typed.clear(); sug_hide(sug);
    typed_watch_end();
    box_fonts_back(box_fonts);
    rich20_fonts_back();
    if (!lock_keep()) watch_stop();
    dir_switched(false);               // back to English: an empty line starts from the left again
    if (changes) { changes->stop(); changes->Release(); changes = nullptr; }
    if (last) { last->Release(); last = nullptr; }
    if (tm) {
      ITfKeystrokeMgr *km = nullptr;
      if (SUCCEEDED(tm->QueryInterface(IID_ITfKeystrokeMgr, (void **)&km))) {
        alt_keys(km, false);
        km->UnadviseKeyEventSink(cid);
        km->Release();
      }
      tm->Release(); tm = nullptr;
    }
    cid = TF_CLIENTID_NULL;
    return S_OK;
  }

  // A classic text box that gives its text only when asked itself: where the engine replaces characters before the
  // cursor (a suggestion that changes a typed letter, two dashes, three full stops), the box's own command does
  // it, at once and outside the text service. Through the text service nothing was replaced there (measured
  // 29 Dec 2026: such a suggestion did nothing). True when the key or the pick is dealt with.
  bool edit_direct(WPARAM vk, uint32_t m, Mode md, const std::string &choice) {
    const HWND box = GetFocus();
    if (!is_classic_edit(box)) return false;
    const std::string before = edit_before(box);
    if (before.empty()) return false;
    const auto end = [](const std::string &t) { return t.size() > 24 ? t.substr(t.size() - 24) : t; };
    if (md == PICK && end(before) != end(sug.made_for)) { sug_hide(sug); return true; }   // the row was made for another place
    RskResult r = md == PICK ? rsk_pick(before.c_str(), choice.c_str()) : rsk_press(before.c_str(), 0, (uint32_t)vk, m, 0);
    bool done = false;
    if (r.action == 2 && r.delete_utf16 > 0 && r.insert) {
      const std::wstring ins = to_wide(r.insert);
      sug_hide(sug); sug.typed.clear();                     // first: the box tells its program of the change
      g_last_key = GetTickCount();
      done = edit_replace(box, r.delete_utf16, ins) || md == PICK;   // a pick that cannot be put in whole is left
    }
    rsk_free(r.insert);
    return done;
  }
  void session(ITfContext *ctx, WPARAM vk, uint32_t m, Mode md, DWORD flags, std::string choice = {}) {
    if (!ctx) return;
    if ((md == KEY || md == PICK) && g_keys_waiting <= 0 && edit_direct(vk, m, md, choice)) return;
    if (ctx != last) { ctx->AddRef(); if (last) last->Release(); last = ctx; }
    EditSession *es = new (std::nothrow) EditSession(ctx, vk, m, md, &sug, this, std::move(choice));
    if (!es) return;
    // A key typed right after the person comes back from another control (for example Word's font box) can find
    // the document not ready for an edit at once; it was lost (seen 23 Dec 2026). Such a key, and every key after
    // it until it has run, is typed as soon as the program allows instead.
    if ((flags & TF_ES_SYNC) && g_keys_waiting > 0) flags = (flags & ~TF_ES_SYNC) | TF_ES_ASYNC;
    auto ask = [&](DWORD f) {
      bool later = (f & TF_ES_ASYNC) != 0;
      if (later) { es->waiting = true; g_keys_waiting++; }
      HRESULT hr = E_FAIL;
      const HRESULT asked = ctx->RequestEditSession(cid, es, f, &hr);
      const bool ok = SUCCEEDED(asked);
      if (later && es->waiting && (!ok || FAILED(hr))) { es->waiting = false; g_keys_waiting--; }   // not taken
      if (!ok || FAILED(hr)) trace("refused", later, ok ? hr : asked, md);   // recording: the program did not take the edit
      return ok && SUCCEEDED(hr);
    };
    // Refused at once: asked again for later, except before Enter or Tab, which the program will have acted on by then.
    // (Enter or Tab pressed while a letter still waits is asked for later, behind that letter, as every key is.)
    if (!ask(flags) && (flags & TF_ES_SYNC) && !es->reached && md != END_OF_LINE) ask((flags & ~TF_ES_SYNC) | TF_ES_ASYNC);
    es->Release();
  }
  void pick(int i) {
    if (i < 0 || i >= (int)sug.raw.size() || !last) return;
    const std::string choice = sug.raw[i];                   // taken first: the row may go while the program answers
    ITfContext *const in = last;                             // the text in use may change while the program answers
    if (stays_out(in) || last != in) return;
    session(in, 0, 0, PICK, TF_ES_ASYNCDONTCARE | TF_ES_READWRITE, choice);
  }

  static bool plain_backspace(WPARAM vk) {
    return vk == VK_BACK && !down(VK_CONTROL) && !down(VK_MENU) && !down(VK_SHIFT) && !down(VK_LWIN) && !down(VK_RWIN) &&
           is_word_document(GetFocus());   // other programs remove the mark alone by themselves
  }
  // PowerPoint: Backspace just after the mark put in between two Rohingya words (the second word deleted) takes the
  // mark and the space together, so no press is spent on a character nobody sees.
  static bool pp_backspace(WPARAM vk) {
    return vk == VK_BACK && !down(VK_CONTROL) && !down(VK_MENU) && !down(VK_SHIFT) && !down(VK_LWIN) && !down(VK_RWIN) &&
           powerpoint_pane(GetFocus());
  }
  // Keys that work the suggestion row. Returns true when the key belongs to the row.
  bool row_key(WPARAM vk, bool act, ITfContext *ctx) {
    // Excel has closed the cell the row belonged to (Enter, Tab, a click): the row goes and the key is Excel's.
    if (sug.visible() && is_excel_sheet(GetFocus())) { if (act) sug_hide(sug); return false; }
    if (!sug.visible() || down(VK_CONTROL) || down(VK_MENU) || down(VK_SHIFT) || down(VK_LWIN) || down(VK_RWIN)) return false;
    if (sug.sel < 0) {
      if (vk != VK_UP) return false;
      if (act) { sug.sel = 0; InvalidateRect(sug.wnd, nullptr, TRUE); }
      return true;
    }
    switch (vk) {
      case VK_LEFT: case VK_UP: if (act && sug.sel > 0) { sug.sel--; InvalidateRect(sug.wnd, nullptr, TRUE); } return true;
      case VK_RIGHT: case VK_DOWN: if (act && sug.sel + 1 < (int)sug.raw.size()) { sug.sel++; InvalidateRect(sug.wnd, nullptr, TRUE); } return true;
      case VK_RETURN: case VK_SPACE: if (act) session(ctx, 0, 0, PICK, TF_ES_SYNC | TF_ES_READWRITE, sug.raw[sug.sel]); return true;
      case VK_ESCAPE: if (act) sug_hide(sug); return true;
    }
    if (act) { sug.sel = -1; InvalidateRect(sug.wnd, nullptr, TRUE); }   // any other key: leave the row and type as usual
    return false;
  }

  STDMETHODIMP OnSetFocus(BOOL) override { InterlockedIncrement(&g_text_moves); sug_hide(sug); sug.typed.clear(); dir_checked = nullptr; return S_OK; }
  passwordbox::Answer kind;            // what is known of the text in use
  // True when the key belongs to the program alone: a password box, or a text for which the program switched
  // keyboards off (see passwordbox.h). Word's document and Excel's sheet are never password boxes and are not asked.
  bool stays_out(ITfContext *ctx, WPARAM vk = 0) {
    const HWND f = GetFocus();
    if (is_word_document(f) || is_excel_sheet(f)) return false;
    // Before the program is asked: a cursor report it sends while answering belongs to this key, not to the mouse.
    g_last_key = GetTickCount();
    const passwordbox::Reason why = box_is_secret(f) ? passwordbox::PASSWORD : kind.reason(ctx, cid, &g_refs, g_text_moves, GetTickCount());
    if (vk == VK_TAB || vk == VK_RETURN) kind.forget();      // the next key may be for another box
    if (kind.news(why)) trace("out", why, 0, 0);
    if (why == passwordbox::NONE) return false;
    g_last_key = GetTickCount();                             // the cursor will move because of this key, not the mouse
    sug_hide(sug); sug.typed.clear(); sug.made_for.clear();
    return true;
  }
  // Whether suggestions made for `ctx` may be shown now. A program can run a session late, when the person is already
  // in another text, or in a password box.
  bool may_show(ITfContext *ctx, TfEditCookie ec, LONG moves_then) {
    const HWND f = GetFocus();
    const bool moved = moves_then != g_text_moves;
    if (moved && tm) {
      ITfDocumentMgr *dm = nullptr; ITfContext *top = nullptr;
      if (SUCCEEDED(tm->GetFocus(&dm)) && dm) { dm->GetTop(&top); dm->Release(); }
      const bool here = top == ctx;
      if (top) top->Release();
      if (!here) return false;
    }
    if (is_word_document(f) || is_excel_sheet(f)) return true;
    return !box_is_secret(f) && !passwordbox::keyboard_off(ctx) && !passwordbox::scope_is_secret(ctx, ec);
  }
  STDMETHODIMP OnTestKeyDown(ITfContext *ctx, WPARAM vk, LPARAM key, BOOL *eaten) override {
    if (stays_out(ctx, vk)) { *eaten = FALSE; return S_OK; }
    if (line_end_again(vk, key)) { *eaten = FALSE; return S_OK; }        // the key itself, after its Sakin: the program's
    if (line_end_same(vk, key)) { *eaten = TRUE; return S_OK; }          // asked once more about the press that was taken
    passed_key = 0;                      // a new press: nothing of an earlier one is left to skip
    // Decided once per press, here; OnKeyDown acts on this answer and does not look at the clipboard again.
    const bool same_press = paste_asked && vk == 'V' && GetMessageTime() == paste_asked_time;
    if (!same_press) {
      paste_asked = false;
      paste_claimed = false; paste_done = false;
      if (ctrl_v(vk) && paste_to_word && GetTickCount() - paste_to_word_at < 5000) paste_to_word = false;   // the one handed back: Word's
      else paste_claimed = plain_paste_key(vk);
      if (ctrl_v(vk)) { paste_asked = true; paste_asked_time = GetMessageTime(); }
    }
    if (paste_claimed) { *eaten = TRUE; return S_OK; }   // carried out in OnKeyDown
    if (row_key(vk, false, ctx)) { *eaten = TRUE; return S_OK; }
    if (plain_backspace(vk) && mark_backspace(ctx, cid, false)) { *eaten = TRUE; return S_OK; }
    if (pp_backspace(vk) && mark_backspace(ctx, cid, false, true)) { *eaten = TRUE; return S_OK; }
    if (alt_key_is_excels()) { *eaten = FALSE; return S_OK; }
    uint32_t m = 0; int a = classify(vk, &m);
    trace("test", vk < '0' ? (long)vk : 0, a, 0);    // which key only for Enter, arrows and the like, never a letter
    if (a != 2 && cell_keys_wait()) switch (vk) {    // not the space that opens the cell, and not a key only held
      case VK_PACKET: case VK_SHIFT: case VK_LSHIFT: case VK_RSHIFT: case VK_CONTROL: case VK_LCONTROL: case VK_RCONTROL:
      case VK_MENU: case VK_LMENU: case VK_RMENU: case VK_LWIN: case VK_RWIN: case VK_CAPITAL: break;
      default: cell_keys_drop((long)vk);
    }
    *eaten = (a == 1 || a == 2);
    // A key the keyboard does not take (Enter, Tab, arrows, Ctrl+V, Ctrl+Z ...): Word and Excel ask only this
    // question and then act on the key themselves, without handing it over. What has to happen at such a key (the
    // Sakin before Enter, the look at pasted lines) is therefore done here. A program that hands the key over as
    // well (browsers) finds it already done.
    if (!*eaten && !(vk == asked_key && GetMessageTime() == asked_time)) {   // asked once more about the same press: done
      BOOL none = FALSE;
      t_line_end_handed = false;
      t_line_end_asking = true;
      key_down(ctx, vk, 0, &none);
      t_line_end_asking = false;
      passed_key = vk; passed_at = GetTickCount();
      // In a Word document and in LibreOffice the Sakin before Enter or Tab goes to the program as typing and would
      // arrive after the key. The key is taken and handed to the program again behind the Sakin, marked by its scan code so that it is known when
      // it comes back. Nothing waits: both are in the program's queue before this call returns.
      if (t_line_end_handed) {
        t_line_end_handed = false;
        const HWND to = GetFocus();
        if (to && PostMessageW(to, WM_KEYDOWN, vk, (key & ~(LPARAM)0x00FF0000) | HANDED_BACK)) {
          line_end_key = vk; line_end_time = GetMessageTime(); line_end_due = true;
          passed_key = 0;
          *eaten = TRUE;
          trace("lineend", (long)vk, 1, 0);
        } else trace("lineend", (long)vk, 0, 0);
      }
    }
    asked_key = vk; asked_time = GetMessageTime();
    return S_OK;
  }
  // Ctrl+V in a Word document with plain Rohingya text on the clipboard (see word_paste_plain).
  static bool ctrl_v(WPARAM vk) {
    return vk == 'V' && down(VK_CONTROL) && !down(VK_MENU) && !down(VK_SHIFT) && !down(VK_LWIN) && !down(VK_RWIN);
  }
  bool plain_paste_key(WPARAM vk) const {
    return ctrl_v(vk) && auto_direction_on() && is_word_document(GetFocus()) && clipboard_is_plain_rohingya();
  }
  STDMETHODIMP OnKeyDown(ITfContext *ctx, WPARAM vk, LPARAM key, BOOL *eaten) override {
    if (stays_out(ctx, vk)) { *eaten = FALSE; return S_OK; }
    if (line_end_again(vk, key, true)) { *eaten = FALSE; return S_OK; }
    if (line_end_same(vk, key)) { *eaten = TRUE; return S_OK; }
    if (ctrl_v(vk) && paste_claimed) {
      *eaten = TRUE;
      if (paste_done) return S_OK;             // handed over twice for one press
      paste_done = true;
      g_fonts_held = false;
      g_last_key = GetTickCount();
      sug_hide(sug);
      word_forget_lines(false);
      dir_checked = nullptr;
      if (!word_paste_plain(GetFocus())) {      // Word would not paste for the keyboard: the key goes to Word after all
        paste_to_word = true; paste_to_word_at = GetTickCount();
        const bool held = (GetAsyncKeyState(VK_CONTROL) & 0x8000) != 0;     // let go already: Ctrl is sent along
        INPUT v[4] = {};
        for (INPUT &k : v) k.type = INPUT_KEYBOARD;
        v[0].ki.wVk = v[3].ki.wVk = VK_CONTROL;
        v[1].ki.wVk = v[2].ki.wVk = 'V';
        v[2].ki.dwFlags = v[3].ki.dwFlags = KEYEVENTF_KEYUP;
        if (!(held ? SendInput(2, v + 1, sizeof(INPUT)) : SendInput(4, v, sizeof(INPUT)))) {
          paste_to_word = false;                 // Windows refused the keys: nothing is on its way to Word
          trace("paste", -1, 0, 0);
        }
      }
      return S_OK;
    }
    if (vk == passed_key && GetTickCount() - passed_at < 150) {   // done a moment ago, when the program asked
      passed_key = 0;
      *eaten = FALSE;
      return S_OK;
    }
    return key_down(ctx, vk, key, eaten);
  }
  // Right Alt held over an Excel sheet with no cell open: the sheet takes no text, and opening a cell would need keys
  // sent while Alt is held. The key stays Excel's there, as on the English keyboard; in an open cell the sign is written.
  static bool alt_key_is_excels() {
    if (!down(VK_RMENU)) return false;
    const HWND f = GetFocus();
    return is_excel_sheet(f) && !excel_shape_selected(f);
  }
  HRESULT key_down(ITfContext *ctx, WPARAM vk, LPARAM key, BOOL *eaten) {
    g_last_key = GetTickCount();
    if (alt_key_is_excels()) { *eaten = FALSE; return S_OK; }
    if (row_key(vk, true, ctx)) { *eaten = TRUE; return S_OK; }
    if (uint32_t m = 0; classify(vk, &m) == 2 && !(m & 2)) {      // not with right Alt held: the keys sent there would be Alt keys
      HWND cell = GetFocus();
      if (excel_cells_selected(cell) && open_excel_cell_then_key(cell, vk, key)) { sug.typed.clear(); *eaten = TRUE; return S_OK; }
      // A key pressed while the cell is still opening goes behind the first one, whichever window has the focus by now.
      if (cell_keys_wait() && cell_keys_add(vk, key)) { *eaten = TRUE; return S_OK; }
    }
    if (pp_backspace(vk) && mark_backspace(ctx, cid, true, true)) { *eaten = TRUE; trace("pp-mark", 2, 0, 0); return S_OK; }
    if (plain_backspace(vk) && mark_backspace(ctx, cid, true)) {
      *eaten = TRUE;
      g_fonts_held = false;
      g_repair.fresh = false; dir_checked = nullptr;
      return S_OK;
    }
    uint32_t m = 0; int a = classify(vk, &m);
    trace("key", vk < '0' ? (long)vk : 0, a, 0);
    *eaten = (a == 1 || a == 2);
    if (*eaten) carry_key_was_typing();
    switch (vk) {
      case VK_SHIFT: case VK_LSHIFT: case VK_RSHIFT: case VK_CONTROL: case VK_LCONTROL: case VK_RCONTROL:
      case VK_MENU: case VK_LMENU: case VK_RMENU: case VK_LWIN: case VK_RWIN: case VK_CAPITAL: break;
      default: if (g_repair.fresh) {      // the first key after a marking
                 g_repair.fresh = false;
                 HWND f = GetFocus();
                 if (a == 2 && is_word_document(f)) word_cursor_before_key(f);
               }
               word_forget_lines(vk == 'Z' && a == 0 && down(VK_CONTROL) && !down(VK_MENU));
               g_fonts_held = (vk == 'Z' || vk == 'Y') && a == 0 && down(VK_CONTROL) && !down(VK_MENU);
               if (a != 2) dir_checked = nullptr;   // the cursor may be on another paragraph now
               // A key that moves the cursor (arrows, Home, End, Page Up, Page Down, Tab) leaves the word typed
               // last: it gets its mark now, as at a space (measured 1 Jan 2027: letters added to a finished word
               // and left with the End key stayed without the mark).
               if (a != 2 && g_word_open && auto_direction_on() && g_word_open == GetFocus() &&
                   ((vk >= VK_PRIOR && vk <= VK_DOWN) || vk == VK_TAB)) word_finish_typed(g_word_open);
    }
    // The first Rohingya letter on an empty line also starts it from the right. Switching the
    // keyboard on is not enough: it may already be on when the program opens or the cursor moves to a new line.
    // Checked once per line typed in, not at every letter.
    if (a == 2 && auto_direction_on()) {
      HWND h = GetFocus();
      if (h && h == dir_checked && is_word_document(h)) {
        long long para = -1;   // the cursor moved to another paragraph by mouse, or the paragraph needs another look
        if (word_caret_needs_check(h, para) || para != dir_para) dir_checked = nullptr;
      }
      if (h && h != dir_checked) {
        dir_checked = h;
        // Everything is read before the cursor's fonts are set: a read after it makes Word drop them again, and the
        // letter then takes Word's fallback font (measured 1 Jan 2027).
        if (is_word_document(h)) { word_caret_needs_check(h, dir_para); word_set_direction(h, true); }
        else if (powerpoint_pane(h)) { powerpoint_set_direction(h); dir_checked = nullptr; }   // looked at each letter:
        // PowerPoint's window keeps the focus across paragraphs and text boxes, and only an empty paragraph is changed
        else switch (box_kind(h)) {
          case BOX_PLAIN: if (GetWindowTextLengthW(h) == 0) box_set_direction(h, true); break;
          case BOX_RICH: if (rich_line_empty(h)) box_set_direction(h, true); break;
          default: break;
        }
      }
    }
    // Paste (Ctrl+V, Shift+Insert) and the style shortcuts (Ctrl+Alt+1, 2, 3 for headings, Ctrl+Shift+N for Normal):
    // Word carries them out after this key has been passed on; the lines they touched are checked just after.
    if (a == 0 && auto_direction_on() && !down(VK_RMENU) && !down(VK_LWIN) && !down(VK_RWIN)) {
      const bool ctrl = down(VK_CONTROL), alt = down(VK_MENU), shift = down(VK_SHIFT);
      if ((vk == 'V' && ctrl && !alt) || (vk == VK_INSERT && shift && !ctrl && !alt) ||
          (vk >= '1' && vk <= '3' && ctrl && alt && !shift) || (vk == 'N' && ctrl && shift && !alt) ||
          (vk == VK_RETURN && ctrl && !alt && !shift))     // Ctrl+Enter posts a comment
        word_after_command(GetFocus());
    }
    if (vk == 'Z' && a == 0 && down(VK_CONTROL) && !down(VK_MENU)) word_after_undo(GetFocus());
    // Enter: the line just finished is looked at once more. Word can drop the right-to-left mark from letters as
    // they are typed (always in a text box), and a sign typed later would then land on the wrong side of them.
    if (vk == VK_RETURN && a == 3 && auto_direction_on()) word_after_command(GetFocus());
    if (a == 2 || a == 3) {
      if (a == 2 && vk != VK_SPACE) box_font_for_rohingya(box_fonts, GetFocus());
      if (a == 2) trace_undo(GetFocus(), 1);
      trace_excel_cell(1);
      const HWND box = a == 3 ? GetFocus() : nullptr;
      if (box && is_classic_edit(box)) {
        // Hidden and forgotten first: the box tells its program of the change before the call returns.
        g_last_key = GetTickCount(); sug_hide(sug); sug.typed.clear();
        if (g_keys_waiting <= 0) edit_end_of_line(box, vk == VK_RETURN);    // not ahead of letters that are still on their way
      }
      else session(ctx, vk, m, a == 3 ? END_OF_LINE : KEY, TF_ES_SYNC | TF_ES_READWRITE);
      if (a == 2) trace_undo(GetFocus(), 2);
      trace_excel_cell(2);
    } else if (vk != VK_BACK && vk != VK_SHIFT && vk != VK_CONTROL && vk != VK_MENU && vk != VK_RMENU && vk != VK_LWIN && vk != VK_RWIN &&
             vk != VK_CAPITAL) sug_hide(sug);   // arrows, shortcuts ...
    if (a != 1 && a != 2 && !sug.typed.empty()) switch (vk) {     // what was typed in an Excel cell (see Suggestions::typed)
      case VK_SHIFT: case VK_LSHIFT: case VK_RSHIFT: case VK_CONTROL: case VK_LCONTROL: case VK_RCONTROL:
      case VK_MENU: case VK_LMENU: case VK_RMENU: case VK_LWIN: case VK_RWIN: case VK_CAPITAL: break;
      case VK_BACK:
        if (down(VK_CONTROL) || down(VK_MENU)) { sug.typed.clear(); break; }
        sug.typed.pop_back();                 // one character: both halves of a letter outside the basic plane
        if (!sug.typed.empty() && sug.typed.back() >= 0xD800 && sug.typed.back() <= 0xDBFF) sug.typed.pop_back();
        break;
      default: sug.typed.clear();             // arrows, Enter, Delete, shortcuts: the cursor may be elsewhere now
    }
    if (vk == VK_RETURN || vk == VK_TAB) {   // in Excel these close the cell: the row goes with it
      WCHAR c[16] = {};
      if (GetClassNameW(GetFocus(), c, 15) && wcsncmp(c, L"EXCEL", 5) == 0) sug_hide(sug);
    }
    return S_OK;
  }
  STDMETHODIMP OnTestKeyUp(ITfContext *, WPARAM, LPARAM, BOOL *eaten) override { *eaten = FALSE; return S_OK; }
  STDMETHODIMP OnKeyUp(ITfContext *ctx, WPARAM vk, LPARAM, BOOL *eaten) override {
    *eaten = FALSE;
    // After the app has deleted a character, the suggestions follow the shorter word.
    if (vk == VK_BACK && !stays_out(ctx)) session(ctx, 0, 0, REFRESH, TF_ES_ASYNCDONTCARE | TF_ES_READ);
    return S_OK;
  }
  // Right Alt with a key writes the English sign of that key. Where the Windows layout has no AltGr (United States),
  // right Alt is a plain Alt key: Windows sends Alt+key as a menu key and never shows it to the key sink above. Those
  // keys are therefore named to Windows one by one as keys of this keyboard; it then hands them over here.
  // Where right Alt is AltGr (Ctrl+Alt), the key comes through the key sink as before.
  static GUID alt_key_name(UINT vk, bool shift) {
    GUID g = {0x1593e520, (unsigned short)vk, (unsigned short)(shift ? 1 : 0), {0xbf, 0x54, 0x09, 0x51, 0x7e, 0x16, 0x86, 0x63}};
    return g;
  }
  static bool alt_key_writes(UINT vk, bool shift) {
    static signed char known[256][2];            // 0 not asked yet, 1 writes, -1 does not: the layout never changes
    signed char &k = known[vk & 255][shift ? 1 : 0];
    if (!k) {
      RskResult r = rsk_press("", 0, vk, shift ? 3u : 2u, 0);
      k = (r.action == 2 && r.insert && *r.insert) ? 1 : -1;
      rsk_free(r.insert);
    }
    return k > 0;
  }
  void alt_keys(ITfKeystrokeMgr *km, bool on) {
    for (UINT vk = 0x30; vk <= 0xDF; vk++) {
      const bool sign = (vk >= VK_OEM_1 && vk <= VK_OEM_3) || vk >= VK_OEM_4;
      if (!(vk <= '9' || (vk >= 'A' && vk <= 'Z') || sign)) continue;          // digits, letters and sign keys only
      for (int shift = 0; shift < 2; shift++) {
        if (!alt_key_writes(vk, shift != 0)) continue;
        const GUID name = alt_key_name(vk, shift != 0);
        TF_PRESERVEDKEY key = {vk, (UINT)(TF_MOD_RALT | (shift ? TF_MOD_SHIFT : 0))};
        if (!on) { km->UnpreserveKey(name, &key); continue; }
        const HRESULT hr = km->PreserveKey(cid, name, &key, L"", 0);
        if (FAILED(hr)) trace("alt", -1, (long)vk, (long)hr);
      }
    }
  }
  STDMETHODIMP OnPreservedKey(ITfContext *ctx, REFGUID name, BOOL *eaten) override {
    *eaten = FALSE;
    if (name.Data1 != 0x1593e520 || !ctx) return S_OK;
    const UINT vk = name.Data2;
    const bool shift = name.Data3 != 0;
    // Only the press this name stands for: right Alt down, Shift as named, nothing else held.
    if (!IsEqualGUID(name, alt_key_name(vk, shift)) || !down(VK_RMENU) || down(VK_SHIFT) != shift ||
        down(VK_CONTROL) || down(VK_LMENU) || down(VK_LWIN) || down(VK_RWIN)) return S_OK;
    TF_STATUS status = {};
    if (FAILED(ctx->GetStatus(&status)) || (status.dwDynamicFlags & TF_SD_READONLY)) return S_OK;   // nothing can be written: the program's key
    if (alt_key_is_excels() || stays_out(ctx)) return S_OK;
    trace("alt", 0, shift ? 1 : 0, 0);
    return key_down(ctx, vk, 0, eaten);
  }
};
static void svc_pick(TextService *t, int i) { if (t) t->pick(i); }
static void svc_hold(TextService *t) { if (t) t->AddRef(); }
static bool svc_may_show(TextService *t, ITfContext *ctx, TfEditCookie ec, LONG moves_then) { return t && t->may_show(ctx, ec, moves_then); }
static void svc_let_go(TextService *t) { if (t) t->Release(); }

// ---- Word: a font box of our own in the ribbon ----
// Word's own font box writes a picked font onto every letter of the selection, and puts its fallback font on the
// Rohingya letters when the picked font has none (see the font lock above). This box never does that. A font
// without Rohingya letters goes into the two left-to-right slots only, so the English text changes and every
// Rohingya letter keeps its font, in one undo step (measured 25 Dec 2026: right-to-left runs identical in the saved
// file, 8 of 8 lines). A font with Rohingya letters goes onto the Rohingya text. The box is a Word add-in that lives
// in this file; it works whether or not the keyboard is switched on.
static const CLSID CLSID_FontBox = {0x233f3edb, 0x9552, 0x49f1, {0x86, 0x57, 0xe7, 0xf8, 0xe2, 0xe2, 0x08, 0xab}};
static const IID IID_AddinEvents = {0xb65ad801, 0xabaf, 0x11d0, {0xbb, 0x8b, 0x00, 0xa0, 0xc9, 0x0f, 0x27, 0x44}};   // IDTExtensibility2
static const IID IID_RibbonSource = {0x000c0396, 0x0000, 0x0000, {0xc0, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00, 0x46}};  // IRibbonExtensibility
static const wchar_t FONT_BOX_ID[] = L"RLI.RohingyaFontBox";
struct IAddinEvents : IDispatch {
  virtual HRESULT STDMETHODCALLTYPE OnConnection(IDispatch *app, int mode, IDispatch *addin, SAFEARRAY **custom) = 0;
  virtual HRESULT STDMETHODCALLTYPE OnDisconnection(int mode, SAFEARRAY **custom) = 0;
  virtual HRESULT STDMETHODCALLTYPE OnAddInsUpdate(SAFEARRAY **custom) = 0;
  virtual HRESULT STDMETHODCALLTYPE OnStartupComplete(SAFEARRAY **custom) = 0;
  virtual HRESULT STDMETHODCALLTYPE OnBeginShutdown(SAFEARRAY **custom) = 0;
};
struct IRibbonSource : IDispatch {
  virtual HRESULT STDMETHODCALLTYPE GetCustomUI(BSTR ribbon, BSTR *xml) = 0;
};
static int CALLBACK font_listed(const LOGFONTW *font, const TEXTMETRICW *, DWORD, LPARAM list) {
  if (font->lfFaceName[0] && font->lfFaceName[0] != L'@') ((std::vector<std::wstring> *)list)->push_back(font->lfFaceName);
  return 1;
}
// The installed fonts by name, each once.
static std::vector<std::wstring> font_names() {
  std::vector<std::wstring> names;
  LOGFONTW all = {};
  all.lfCharSet = DEFAULT_CHARSET;
  HDC dc = GetDC(nullptr);
  if (dc) { EnumFontFamiliesExW(dc, &all, font_listed, (LPARAM)&names, 0); ReleaseDC(nullptr, dc); }
  std::sort(names.begin(), names.end(), [](const std::wstring &a, const std::wstring &b) { return _wcsicmp(a.c_str(), b.c_str()) < 0; });
  names.erase(std::unique(names.begin(), names.end(), [](const std::wstring &a, const std::wstring &b) { return _wcsicmp(a.c_str(), b.c_str()) == 0; }), names.end());
  return names;
}
// The font is applied to the selection of the Word that `app` is. True when Word took it.
static bool font_box_apply(IDispatch *app, const std::wstring &typed) {
  const std::vector<std::wstring> names = font_names();
  std::wstring name;
  for (const std::wstring &n : names) if (_wcsicmp(n.c_str(), typed.c_str()) == 0) name = n;
  if (name.empty()) return false;
  pick_look(true);                       // the font lock is not to follow a pick made in this box
  IDispatch *sel = disp_get(app, L"Selection");
  IDispatch *font = sel ? disp_get(sel, L"Font") : nullptr;
  if (!font) { if (sel) sel->Release(); return false; }
  long start = 0, end = 0;
  std::wstring text;
  IDispatch *range = disp_get(sel, L"Range");
  const bool some = disp_get_long(sel, L"Start", start) && disp_get_long(sel, L"End", end) && end > start;
  bool rohingya = false, read = false;
  if (some && range && end - start <= 200000 && disp_get_str(range, L"Text", text)) {
    read = true;
    for (size_t i = 0; i < text.size() && !rohingya; i++) rohingya = is_rohingya_at(text, i);
  }
  if (range) range->Release();
  IDispatch *undo = disp_get(app, L"UndoRecord");
  bool open = false, done = false;
  if (undo) {
    VARIANT title; VariantInit(&title); title.vt = VT_BSTR; title.bstrVal = SysAllocString(L"Font");
    open = SUCCEEDED(disp_call(undo, L"StartCustomRecord", DISPATCH_METHOD, nullptr, &title));
    VariantClear(&title);
  }
  if (font_has_rohingya(name)) {
    // A Rohingya font goes onto the Rohingya letters only, into all their slots as Word's own box does. Text that
    // holds no Rohingya, and an empty selection, take the font Word's own way. Text that could not be read gets
    // the one slot.
    if (!some || (read && !rohingya)) done = disp_put_str(font, L"Name", name.c_str());
    else if (!read) done = disp_put_str(font, L"NameBi", name.c_str());
    else {
      IDispatch *whole = disp_get(sel, L"Range");
      done = whole != nullptr;
      long cells = 0;                    // the end of a table cell is two characters of the text and one place in Word
      for (size_t i = 0; whole && i < text.size();) {
        if (!is_rohingya_at(text, i)) { if (text[i] == 7) cells++; i++; continue; }
        size_t j = i;
        while (j < text.size() && (is_rohingya_at(text, j) || text[j] == 0x200C || text[j] == 0x200D)) j += is_rohingya_at(text, j) ? 2 : 1;
        IDispatch *part = disp_get(whole, L"Duplicate");
        std::wstring check;
        IDispatch *letters = part && disp_put_long(part, L"Start", start + (long)i - cells) && disp_put_long(part, L"End", start + (long)j - cells) &&
                             disp_get_str(part, L"Text", check) && check == text.substr(i, j - i) ? disp_get(part, L"Font") : nullptr;
        // Both: "Name" alone left the right-to-left slot with the old font, so nothing changed on screen
        // (measured 29 Dec 2026, build 35); the right-to-left slot alone was drawn unjoined (build 34).
        if (!letters || !disp_put_str(letters, L"Name", name.c_str()) || !disp_put_str(letters, L"NameBi", name.c_str())) done = false;
        if (letters) letters->Release();
        if (part) part->Release();
        i = j;
      }
      if (whole) whole->Release();
    }
  } else {
    const bool ascii = disp_put_str(font, L"NameAscii", name.c_str());
    done = disp_put_str(font, L"NameOther", name.c_str()) && ascii;
  }
  for (int i = 0; open && i < 3; i++) open = FAILED(disp_call(undo, L"EndCustomRecord", DISPATCH_METHOD, nullptr));
  if (undo) undo->Release();
  font->Release(); sel->Release();
  return done;
}
class FontBox : public IAddinEvents, public IRibbonSource {
  LONG refs = 1;
  IDispatch *app = nullptr, *ribbon = nullptr;
  std::vector<std::wstring> names;
  enum { LOADED = 101, COUNT, LABEL, CHANGE, TEXT };
  void let_go() { if (ribbon) ribbon->Release(); if (app) app->Release(); ribbon = app = nullptr; }
public:
  FontBox() { InterlockedIncrement(&g_refs); }
  virtual ~FontBox() { let_go(); InterlockedDecrement(&g_refs); }
  STDMETHODIMP QueryInterface(REFIID riid, void **pp) override {
    if (riid == IID_IUnknown || riid == IID_IDispatch || riid == IID_AddinEvents) *pp = static_cast<IAddinEvents *>(this);
    else if (riid == IID_RibbonSource) *pp = static_cast<IRibbonSource *>(this);
    else { *pp = nullptr; return E_NOINTERFACE; }
    AddRef(); return S_OK;
  }
  STDMETHODIMP_(ULONG) AddRef() override { return InterlockedIncrement(&refs); }
  STDMETHODIMP_(ULONG) Release() override { LONG n = InterlockedDecrement(&refs); if (!n) delete this; return n; }
  STDMETHODIMP GetTypeInfoCount(UINT *n) override { if (n) *n = 0; return S_OK; }
  STDMETHODIMP GetTypeInfo(UINT, LCID, ITypeInfo **info) override { if (info) *info = nullptr; return E_NOTIMPL; }
  STDMETHODIMP GetIDsOfNames(REFIID, LPOLESTR *name, UINT n, LCID, DISPID *id) override {
    static const struct { const wchar_t *name; DISPID id; } known[] = {
      {L"RliFontLoaded", LOADED}, {L"RliFontCount", COUNT}, {L"RliFontLabel", LABEL}, {L"RliFontChange", CHANGE},
      {L"RliFontText", TEXT}};
    if (!name || !id || n != 1) return E_INVALIDARG;
    for (const auto &k : known) if (_wcsicmp(name[0], k.name) == 0) { id[0] = k.id; return S_OK; }
    id[0] = DISPID_UNKNOWN;
    return DISP_E_UNKNOWNNAME;
  }
  // Word calls these by the names given in the ribbon description below; the arguments come last one first.
  STDMETHODIMP Invoke(DISPID id, REFIID, LCID, WORD, DISPPARAMS *args, VARIANT *result, EXCEPINFO *, UINT *) override {
    if (result) VariantInit(result);
    switch (id) {
      case LOADED:
        if (args && args->cArgs >= 1 && args->rgvarg[0].vt == VT_DISPATCH && args->rgvarg[0].pdispVal) {
          if (ribbon) ribbon->Release();
          ribbon = args->rgvarg[0].pdispVal; ribbon->AddRef();
        }
        return S_OK;
      case TEXT:                         // the box is shown empty: the same font can then be picked again
        if (result) { result->vt = VT_BSTR; result->bstrVal = SysAllocString(L""); }
        return S_OK;
      case COUNT:
        names = font_names();
        if (names.size() > 1000) names.resize(1000);     // the most a ribbon list holds
        if (result) { result->vt = VT_I4; result->lVal = (LONG)names.size(); }
        return S_OK;
      case LABEL: {
        VARIANT index; VariantInit(&index);
        if (!args || args->cArgs < 1 || FAILED(VariantChangeType(&index, &args->rgvarg[0], 0, VT_I4))) return E_INVALIDARG;
        if (result) {
          result->vt = VT_BSTR;
          result->bstrVal = SysAllocString(index.lVal >= 0 && (size_t)index.lVal < names.size() ? names[index.lVal].c_str() : L"");
        }
        return S_OK;
      }
      case CHANGE: {
        VARIANT text; VariantInit(&text);
        if (!args || args->cArgs < 1 || FAILED(VariantChangeType(&text, &args->rgvarg[0], 0, VT_BSTR))) return E_INVALIDARG;
        const bool named = text.bstrVal && text.bstrVal[0];
        if (app && named) {
          font_box_apply(app, text.bstrVal);
          // Whether Word took the font or not, the text is still selected and the focus comes from this box.
          IDispatch *sel = disp_get(app, L"Selection");
          g_pick.own = word_selection_place(sel, g_pick.own_story, g_pick.own_start, g_pick.own_end) && g_pick.own_end > g_pick.own_start;   // see pick_own_next
          if (sel) sel->Release();
        }
        VariantClear(&text);
        if (named && ribbon) {
          VARIANT box; VariantInit(&box); box.vt = VT_BSTR; box.bstrVal = SysAllocString(L"RliFontBox");
          disp_call(ribbon, L"InvalidateControl", DISPATCH_METHOD, nullptr, &box);
          VariantClear(&box);
        }
        return S_OK;
      }
    }
    return DISP_E_MEMBERNOTFOUND;
  }
  STDMETHODIMP OnConnection(IDispatch *word, int, IDispatch *, SAFEARRAY **) override {
    if (app) app->Release();
    if ((app = word) != nullptr) app->AddRef();
    pick_start();                        // the keys after a pick in this box are looked at: see pick_own_next
    // The font lock also works in a Word where the keyboard has not been switched on yet.
    if (!g_watch.hook && !g_lock.kept) { watch_start(); if (!lock_keep()) watch_stop(); }
    return S_OK;
  }
  STDMETHODIMP OnDisconnection(int, SAFEARRAY **) override { let_go(); return S_OK; }
  STDMETHODIMP OnAddInsUpdate(SAFEARRAY **) override { return S_OK; }
  STDMETHODIMP OnStartupComplete(SAFEARRAY **) override { return S_OK; }
  STDMETHODIMP OnBeginShutdown(SAFEARRAY **) override { return S_OK; }
  STDMETHODIMP GetCustomUI(BSTR ribbon, BSTR *xml) override {
    if (!xml) return E_POINTER;
    *xml = nullptr;
    if (!ribbon || _wcsicmp(ribbon, L"Microsoft.Word.Document") != 0) return S_OK;
    *xml = SysAllocString(
      L"<customUI xmlns=\"http://schemas.microsoft.com/office/2009/07/customui\" onLoad=\"RliFontLoaded\"><ribbon><tabs>"
      L"<tab idMso=\"TabHome\"><group id=\"RliFontGroup\" label=\"Rohingya\" insertAfterMso=\"GroupFont\" autoScale=\"true\">"
      L"<comboBox id=\"RliFontBox\" label=\"Font\" showLabel=\"false\" sizeString=\"WWWWWW\" getItemCount=\"RliFontCount\" "
      L"getItemLabel=\"RliFontLabel\" getText=\"RliFontText\" onChange=\"RliFontChange\" screentip=\"Font for text with Rohingya\" "
      L"supertip=\"Changes the font of the English text and leaves Rohingya letters in their Rohingya font. "
      L"Pick a Rohingya font to change the Rohingya text.\"/>"
      L"</group></tab></tabs></ribbon></customUI>");
    return *xml ? S_OK : E_OUTOFMEMORY;
  }
};

// ---- COM class factory ----
class Factory : public IClassFactory {
public:
  STDMETHODIMP QueryInterface(REFIID riid, void **pp) override {
    if (riid == IID_IUnknown || riid == IID_IClassFactory) { *pp = this; AddRef(); return S_OK; }
    *pp = nullptr; return E_NOINTERFACE;
  }
  STDMETHODIMP_(ULONG) AddRef() override { InterlockedIncrement(&g_refs); return 2; }
  STDMETHODIMP_(ULONG) Release() override { InterlockedDecrement(&g_refs); return 1; }
  STDMETHODIMP CreateInstance(IUnknown *outer, REFIID riid, void **pp) override {
    *pp = nullptr;
    if (outer) return CLASS_E_NOAGGREGATION;
    TextService *t = new (std::nothrow) TextService();
    if (!t) return E_OUTOFMEMORY;
    HRESULT hr = t->QueryInterface(riid, pp); t->Release(); return hr;
  }
  STDMETHODIMP LockServer(BOOL lock) override { if (lock) InterlockedIncrement(&g_refs); else InterlockedDecrement(&g_refs); return S_OK; }
};
static Factory g_factory;
class FontBoxFactory : public Factory {
public:
  STDMETHODIMP CreateInstance(IUnknown *outer, REFIID riid, void **pp) override {
    *pp = nullptr;
    if (outer) return CLASS_E_NOAGGREGATION;
    FontBox *box = new (std::nothrow) FontBox();
    if (!box) return E_OUTOFMEMORY;
    HRESULT hr = box->QueryInterface(riid, pp); box->Release(); return hr;
  }
};
static FontBoxFactory g_font_box_factory;

// ---- Registration ----
static LANGID configured_langid() {
  DWORD v = 0, sz = sizeof v;
  if (RegGetValueW(HKEY_LOCAL_MACHINE, CONFIG_KEY, L"LangId", RRF_RT_REG_DWORD, nullptr, &v, &sz) == ERROR_SUCCESS && v) return (LANGID)v;
  return 0x2000;  // not set by Setup: the keyboard's own language number (Windows shows "Private use (qaa-Latn)")
}
static std::wstring guid_str(REFGUID g) { WCHAR b[64]; StringFromGUID2(g, b, 64); return b; }

// The path programs load the keyboard from: this file. On ARM64 Windows x64 and ARM64 programs read the same entry, so
// there it is the Arm64X forwarder beside this file (build-arm64.sh), which leads each program to its own keyboard file.
static void server_path(WCHAR (&path)[MAX_PATH]) {
  GetModuleFileNameW(g_inst, path, MAX_PATH);
#if defined(__aarch64__)
  std::wstring both(path);
  both = both.substr(0, both.find_last_of(L'\\') + 1) + L"RLIRohingyaPhonetic-arm64x.dll";
  if (both.size() < MAX_PATH && GetFileAttributesW(both.c_str()) != INVALID_FILE_ATTRIBUTES) wcscpy(path, both.c_str());
#endif
}
static HRESULT register_com() {
  WCHAR path[MAX_PATH]; server_path(path);
  std::wstring key = L"Software\\Classes\\CLSID\\" + guid_str(CLSID_RLI);
  HKEY k;
  if (RegCreateKeyExW(HKEY_LOCAL_MACHINE, key.c_str(), 0, nullptr, 0, KEY_WRITE, nullptr, &k, nullptr)) return E_FAIL;
  RegSetValueExW(k, nullptr, 0, REG_SZ, (const BYTE *)NAME, sizeof NAME);
  RegCloseKey(k);
  if (RegCreateKeyExW(HKEY_LOCAL_MACHINE, (key + L"\\InprocServer32").c_str(), 0, nullptr, 0, KEY_WRITE, nullptr, &k, nullptr)) return E_FAIL;
  RegSetValueExW(k, nullptr, 0, REG_SZ, (const BYTE *)path, (DWORD)((wcslen(path) + 1) * sizeof(WCHAR)));
  static const wchar_t apt[] = L"Apartment";
  RegSetValueExW(k, L"ThreadingModel", 0, REG_SZ, (const BYTE *)apt, sizeof apt);
  RegCloseKey(k);
  return S_OK;
}
static bool reg_text(HKEY k, const wchar_t *name, const std::wstring &text) {
  return RegSetValueExW(k, name, 0, REG_SZ, (const BYTE *)text.c_str(), (DWORD)((text.size() + 1) * sizeof(WCHAR))) == ERROR_SUCCESS;
}
// The font box: its class, and its entry in Word's list of add-ins (loaded when Word starts).
static const wchar_t FONT_BOX_ADDIN[] = L"Software\\Microsoft\\Office\\Word\\Addins\\RLI.RohingyaFontBox";
static HRESULT register_font_box() {
  WCHAR path[MAX_PATH]; server_path(path);
  const std::wstring id = guid_str(CLSID_FontBox), cls = L"Software\\Classes\\CLSID\\" + id;
  static const wchar_t title[] = L"Rohingya Phonetic Keyboard font box";
  HKEY k;
  bool ok = true;
  if (RegCreateKeyExW(HKEY_LOCAL_MACHINE, cls.c_str(), 0, nullptr, 0, KEY_WRITE, nullptr, &k, nullptr)) return E_FAIL;
  ok = reg_text(k, nullptr, title) && ok; RegCloseKey(k);
  if (RegCreateKeyExW(HKEY_LOCAL_MACHINE, (cls + L"\\InprocServer32").c_str(), 0, nullptr, 0, KEY_WRITE, nullptr, &k, nullptr)) return E_FAIL;
  ok = reg_text(k, nullptr, path) && reg_text(k, L"ThreadingModel", L"Apartment") && ok; RegCloseKey(k);
  if (RegCreateKeyExW(HKEY_LOCAL_MACHINE, (cls + L"\\ProgID").c_str(), 0, nullptr, 0, KEY_WRITE, nullptr, &k, nullptr)) return E_FAIL;
  ok = reg_text(k, nullptr, FONT_BOX_ID) && ok; RegCloseKey(k);
  if (RegCreateKeyExW(HKEY_LOCAL_MACHINE, (std::wstring(L"Software\\Classes\\") + FONT_BOX_ID + L"\\CLSID").c_str(), 0, nullptr, 0, KEY_WRITE, nullptr, &k, nullptr)) return E_FAIL;
  ok = reg_text(k, nullptr, id) && ok; RegCloseKey(k);
  if (RegCreateKeyExW(HKEY_LOCAL_MACHINE, FONT_BOX_ADDIN, 0, nullptr, 0, KEY_WRITE, nullptr, &k, nullptr)) return E_FAIL;
  const DWORD at_start = 3;
  ok = reg_text(k, L"FriendlyName", title) && ok;
  ok = reg_text(k, L"Description", L"A font box that changes English text and leaves Rohingya letters in their Rohingya font.") && ok;
  ok = RegSetValueExW(k, L"LoadBehavior", 0, REG_DWORD, (const BYTE *)&at_start, sizeof at_start) == ERROR_SUCCESS && ok;
  RegCloseKey(k);
  return ok ? S_OK : E_FAIL;
}
static void unregister_font_box() {
  RegDeleteTreeW(HKEY_LOCAL_MACHINE, FONT_BOX_ADDIN);
  RegDeleteTreeW(HKEY_LOCAL_MACHINE, (std::wstring(L"Software\\Classes\\") + FONT_BOX_ID).c_str());
  RegDeleteTreeW(HKEY_LOCAL_MACHINE, (L"Software\\Classes\\CLSID\\" + guid_str(CLSID_FontBox)).c_str());
}

static HRESULT register_tip(bool add) {
  HRESULT hr;
  ITfInputProcessorProfileMgr *pm = nullptr;
  hr = CoCreateInstance(CLSID_TF_InputProcessorProfiles, nullptr, CLSCTX_INPROC_SERVER, IID_ITfInputProcessorProfileMgr, (void **)&pm);
  if (FAILED(hr)) return hr;
  // Registered under the four transient numbers Windows may lend Rohingya and under English (United States), so the
  // keyboard is ready for every user of the PC. It is switched on by default for the one number Setup chose: its own
  // language, 0x2000 (Windows names it "Private use (qaa-Latn)"). Being switched on by default
  // is what put 2.0.0 in every list on real PCs; 2.0.1-2.0.3 (all off) were missing on real PCs. The others stay off:
  // the language helper uses them only when Windows refuses the chosen one.
  LANGID ids[6] = {0x2000, 0x2400, 0x2800, 0x2C00, 0x0409, configured_langid()};
  int n = (ids[5] == 0x2000 || ids[5] == 0x2400 || ids[5] == 0x2800 || ids[5] == 0x2C00 || ids[5] == 0x0409) ? 5 : 6;
  hr = S_OK;
  if (add) {
    WCHAR path[MAX_PATH]; GetModuleFileNameW(g_inst, path, MAX_PATH);
    for (int i = 0; i < n && SUCCEEDED(hr); i++)
      hr = pm->RegisterProfile(CLSID_RLI, ids[i], GUID_PROFILE, LIST_NAME, (ULONG)wcslen(LIST_NAME), path, (ULONG)wcslen(path), 0, nullptr, 0, ids[i] == ids[5] ? TRUE : FALSE, 0);
  } else {
    for (int i = 0; i < n; i++) pm->UnregisterProfile(CLSID_RLI, ids[i], GUID_PROFILE, 0);
  }
  pm->Release();
  if (FAILED(hr) && add) return hr;
  ITfCategoryMgr *cm = nullptr;
  if (SUCCEEDED(CoCreateInstance(CLSID_TF_CategoryMgr, nullptr, CLSCTX_INPROC_SERVER, IID_ITfCategoryMgr, (void **)&cm))) {
    const GUID cats[] = {GUID_TFCAT_TIP_KEYBOARD, TIPCAP_IMMERSIVESUPPORT, TIPCAP_SYSTRAYSUPPORT, TIPCAP_COMLESS, TIPCAP_UIELEMENTENABLED};
    for (const GUID &c : cats) {
      if (add) cm->RegisterCategory(CLSID_RLI, c, CLSID_RLI); else cm->UnregisterCategory(CLSID_RLI, c, CLSID_RLI);
    }
    cm->Release();
  }
  if (!add) {
    // Last, the keyboard's own record in the text framework goes as a whole (Windows' own call for it). Taking the
    // profiles and categories away one by one left the emptied record behind (measured on Windows Server 2025 and 2022).
    ITfInputProcessorProfiles *profiles = nullptr;
    if (SUCCEEDED(CoCreateInstance(CLSID_TF_InputProcessorProfiles, nullptr, CLSCTX_INPROC_SERVER, IID_ITfInputProcessorProfiles, (void **)&profiles))) {
      profiles->Unregister(CLSID_RLI);
      profiles->Release();
    }
  }
  return S_OK;
}

extern "C" {
BOOL WINAPI DllMain(HINSTANCE h, DWORD why, LPVOID reserved) {
  if (why == DLL_PROCESS_ATTACH) { g_inst = h; DisableThreadLibraryCalls(h); }
  // Window classes of a DLL stay registered after it is unloaded; a later copy loaded in the same app must not find a
  // class that still points into the old one. (Skipped when the whole app is closing.)
  if (why == DLL_PROCESS_DETACH && !reserved) UnregisterClassW(SUG_CLASS, h);
  return TRUE;
}
STDAPI DllGetClassObject(REFCLSID clsid, REFIID riid, void **pp) {
  if (clsid == CLSID_FontBox) return g_font_box_factory.QueryInterface(riid, pp);
  if (clsid != CLSID_RLI) { *pp = nullptr; return CLASS_E_CLASSNOTAVAILABLE; }
  return g_factory.QueryInterface(riid, pp);
}
STDAPI DllCanUnloadNow() { return g_refs == 0 ? S_OK : S_FALSE; }
STDAPI DllRegisterServer() {
  HRESULT hr = register_com();
  if (SUCCEEDED(hr)) hr = register_tip(true);
  if (SUCCEEDED(hr)) register_font_box();       // the keyboard does not depend on it
  return hr;
}
STDAPI DllUnregisterServer() {
  register_tip(false);
  unregister_font_box();
  RegDeleteTreeW(HKEY_LOCAL_MACHINE, (L"Software\\Classes\\CLSID\\" + guid_str(CLSID_RLI)).c_str());
  return S_OK;
}
}
