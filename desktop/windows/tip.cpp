// RLI Rohingya Phonetic for Windows: a Text Services Framework (TSF) keyboard.
// Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute.
// The typing rules come from the same Rust engine as the phone keyboard (rsk.h).
// Nothing typed is stored or sent; this DLL has no network code.
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <ole2.h>
#include <olectl.h>
#include <msctf.h>
#include <string>
#include <vector>
#include <new>
#include <richedit.h>
#include <cwchar>
#include "rsk.h"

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

// {B9D4760F-4C07-44E5-86C5-54B783A942D2}
static const CLSID CLSID_RLI = {0xb9d4760f, 0x4c07, 0x44e5, {0x86, 0xc5, 0x54, 0xb7, 0x83, 0xa9, 0x42, 0xd2}};
// {0BF6E755-2B23-405A-9AD0-885B6636A4AB}
static const GUID GUID_PROFILE = {0x0bf6e755, 0x2b23, 0x405a, {0x9a, 0xd0, 0x88, 0x5b, 0x66, 0x36, 0xa4, 0xab}};
static const wchar_t NAME[] = L"RLI Rohingya Phonetic";
static const wchar_t CONFIG_KEY[] = L"Software\\Rohingya Language Institute\\RLI Rohingya Phonetic";

static HINSTANCE g_inst;
static LONG g_refs;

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
static const wchar_t SUG_CLASS[] = L"RLIRohingyaPhoneticSuggestions";
struct Suggestions {
  std::vector<std::string> raw;      // UTF-8, as the engine gave them
  std::vector<std::wstring> shown;
  std::vector<RECT> cells;
  int sel = -1;
  HWND wnd = nullptr;
  HFONT font = nullptr;
  int dpi = 96;                       // screen scale, so the row is the same size on high-resolution screens
  bool visible() const { return !raw.empty(); }
};
static LRESULT CALLBACK sug_proc(HWND h, UINT m, WPARAM w, LPARAM l) {
  Suggestions *s = (Suggestions *)GetWindowLongPtrW(h, 0);
  switch (m) {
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
  if (s.wnd) ShowWindow(s.wnd, SW_HIDE);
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
    if (!s.wnd) return;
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
    int W = x + 1, X = caret->left, Y = caret->bottom + 4;
    MONITORINFO mi = {}; mi.cbSize = sizeof mi;
    POINT pt = {caret->left, caret->bottom};
    if (GetMonitorInfoW(MonitorFromPoint(pt, MONITOR_DEFAULTTONEAREST), &mi)) {
      if (X + W > mi.rcWork.right) X = mi.rcWork.right - W;
      if (X < mi.rcWork.left) X = mi.rcWork.left;
      if (Y + h > mi.rcWork.bottom) Y = caret->top - h - 4;   // no room below: show it above the line
    }
    SetWindowPos(s.wnd, HWND_TOPMOST, X, Y, W, h, SWP_NOACTIVATE | SWP_SHOWWINDOW);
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
  if (!suggestions_on()) return;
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
class EditSession final : public ITfEditSession {
  LONG refs = 1;
  ITfContext *ctx;
  WPARAM vk; uint32_t mods; Mode mode; std::string choice;
  Suggestions *sug; TextService *owner;
public:
  EditSession(ITfContext *c, WPARAM v, uint32_t m, Mode md, Suggestions *s, TextService *o, std::string ch = {})
    : ctx(c), vk(v), mods(m), mode(md), choice(std::move(ch)), sug(s), owner(o) { ctx->AddRef(); }
  ~EditSession() { ctx->Release(); }
  STDMETHODIMP QueryInterface(REFIID riid, void **pp) override {
    if (riid == IID_IUnknown || riid == IID_ITfEditSession) { *pp = this; AddRef(); return S_OK; }
    *pp = nullptr; return E_NOINTERFACE;
  }
  STDMETHODIMP_(ULONG) AddRef() override { return InterlockedIncrement(&refs); }
  STDMETHODIMP_(ULONG) Release() override { LONG n = InterlockedDecrement(&refs); if (!n) delete this; return n; }

  // Text before the cursor (up to 64 UTF-16 units).
  static std::string before_of(TfEditCookie ec, ITfRange *range) {
    std::wstring before;
    ITfRange *back = nullptr;
    if (SUCCEEDED(range->Clone(&back))) {
      LONG moved = 0;
      back->Collapse(ec, TF_ANCHOR_START);
      back->ShiftStart(ec, -64, &moved, nullptr);
      WCHAR buf[80]; ULONG n = 0;
      if (SUCCEEDED(back->GetText(ec, 0, buf, 79, &n))) before.assign(buf, n);
      back->Release();
    }
    return to_utf8(before);
  }
  // Shows the suggestions for `before` under the range's position on screen.
  void show(TfEditCookie ec, ITfRange *at, const std::string &before) {
    if (!sug) return;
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
    TF_SELECTION sel; ULONG got = 0;
    if (FAILED(ctx->GetSelection(ec, TF_DEFAULT_SELECTION, 1, &sel, &got)) || got != 1) return E_FAIL;
    ITfRange *range = sel.range;
    std::string b8 = before_of(ec, range);
    if (mode == REFRESH) { show(ec, range, b8); range->Release(); return S_OK; }
    RskResult r = mode == END_OF_LINE ? rsk_end_of_line(b8.c_str(), 0)
                : mode == PICK ? rsk_pick(b8.c_str(), choice.c_str())
                : rsk_press(b8.c_str(), 0, (uint32_t)vk, mods, 0);
    if (r.action == 2) {
      std::wstring ins = to_wide(r.insert);
      ITfRange *target = nullptr;
      if (SUCCEEDED(range->Clone(&target))) {
        LONG moved = 0;
        if (r.delete_utf16) target->ShiftStart(ec, -(LONG)r.delete_utf16, &moved, nullptr);
        target->SetText(ec, 0, ins.c_str(), (LONG)ins.size());
        target->Collapse(ec, TF_ANCHOR_END);
        TF_SELECTION s2 = {};
        s2.range = target; s2.style.ase = TF_AE_NONE; s2.style.fInterimChar = FALSE;
        ctx->SetSelection(ec, 1, &s2);
        if (mode == KEY) {
          // The text before the cursor now: the old text minus what was deleted, plus what was inserted.
          std::wstring wb = to_wide(b8.c_str());
          wb.resize(wb.size() > r.delete_utf16 ? wb.size() - r.delete_utf16 : 0);
          show(ec, target, to_utf8(wb + ins));
        } else if (sug) sug_hide(*sug);
        target->Release();
      }
    } else if (sug) sug_hide(*sug);
    rsk_free(r.insert);
    range->Release();
    return S_OK;
  }
};


// ---- Line direction: Rohingya lines start from the right, English lines from the left ----
// Windows lets the APP decide where a line starts (like Arabic and Urdu: Word's Right-to-left button, Ctrl+Right Shift
// in Notepad and text boxes). So, when the keyboard is switched ON at an EMPTY line, it presses Ctrl+Right Shift for
// the person; when it is switched OFF (to English) at an empty line, Ctrl+Left Shift. Lines with text are never moved.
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
// When Ctrl+Shift is the person's "switch language" shortcut, pressing it for them would switch the keyboard: never.
static bool ctrl_shift_is_taken() { return toggle_is(L"Language Hotkey", L"2") || toggle_is(L"Hotkey", L"2"); }
enum BoxKind { BOX_PLAIN, BOX_RICH, BOX_OTHER };
static BoxKind box_kind(HWND h) {
  WCHAR c[64] = {}; if (!h || !GetClassNameW(h, c, 63)) return BOX_OTHER;
  for (WCHAR *q = c; *q; q++) *q = (WCHAR)towlower(*q);
  if (wcsstr(c, L"richedit")) {
    LRESULT mode = SendMessageW(h, EM_GETTEXTMODE, 0, 0);
    return (mode & TM_PLAINTEXT) ? BOX_PLAIN : BOX_RICH;    // Notepad is a plain-text RichEdit box
  }
  if (wcscmp(c, L"edit") == 0) return BOX_PLAIN;
  return BOX_OTHER;                                         // Word, browsers ...: the line is read through TSF
}
// For RichEdit boxes: is the line with the cursor empty?
static bool rich_line_empty(HWND h) {
  CHARRANGE cr = {}; SendMessageW(h, EM_EXGETSEL, 0, (LPARAM)&cr);
  LRESULT line = SendMessageW(h, EM_EXLINEFROMCHAR, 0, cr.cpMin);
  LRESULT idx = SendMessageW(h, EM_LINEINDEX, line, 0);
  return idx >= 0 && SendMessageW(h, EM_LINELENGTH, idx, 0) == 0;
}
static bool caret_rect(RECT *r) {
  GUITHREADINFO gi = {}; gi.cbSize = sizeof gi;
  if (!GetGUIThreadInfo(GetCurrentThreadId(), &gi) || !gi.hwndCaret) return false;
  *r = gi.rcCaret; return true;
}
static struct {
  HWND target = nullptr; bool rtl = false; DWORD until = 0; UINT_PTR timer = 0;
  bool empty_line = false; HWND empty_wnd = nullptr; RECT empty_caret = {};   // the last line known to be empty
} g_dir;
static void dir_mark_empty(bool empty) {
  g_dir.empty_line = empty;
  if (empty) { g_dir.empty_wnd = GetFocus(); if (!caret_rect(&g_dir.empty_caret)) g_dir.empty_line = false; }
}
static bool dir_still_on_empty_line() {
  RECT r;
  return g_dir.empty_line && g_dir.empty_wnd == GetFocus() && caret_rect(&r) && EqualRect(&r, &g_dir.empty_caret);
}
static bool any_modifier_down() {
  const int k[] = {VK_SHIFT, VK_CONTROL, VK_MENU, VK_LWIN, VK_RWIN};
  for (int v : k) if (GetAsyncKeyState(v) & 0x8000) return true;
  return false;
}
static void dir_press(bool rtl) {
  INPUT in[4] = {};
  WORD shift = rtl ? VK_RSHIFT : VK_LSHIFT, scan = rtl ? 0x36 : 0x2A;
  in[0].type = INPUT_KEYBOARD; in[0].ki.wVk = VK_LCONTROL; in[0].ki.wScan = 0x1D;
  in[1].type = INPUT_KEYBOARD; in[1].ki.wVk = shift; in[1].ki.wScan = scan;
  in[2] = in[1]; in[2].ki.dwFlags = KEYEVENTF_KEYUP;
  in[3] = in[0]; in[3].ki.dwFlags = KEYEVENTF_KEYUP;
  SendInput(4, in, sizeof(INPUT));
}
// Waits (up to 2 seconds) until the switching keys (Win+Space, Alt+Shift ...) are let go, then presses.
static void CALLBACK dir_timer(HWND, UINT, UINT_PTR id, DWORD) {
  if (any_modifier_down() && GetTickCount() < g_dir.until) return;
  KillTimer(nullptr, id); g_dir.timer = 0;
  if (!any_modifier_down() && g_dir.target && GetFocus() == g_dir.target) dir_press(g_dir.rtl);
  g_dir.target = nullptr;
  InterlockedDecrement(&g_refs);       // the DLL may be unloaded again
}
static void dir_schedule(HWND target, bool rtl) {
  if (!target || ctrl_shift_is_taken()) return;
  g_dir.target = target; g_dir.rtl = rtl; g_dir.until = GetTickCount() + 2000;
  if (!g_dir.timer) {
    g_dir.timer = SetTimer(nullptr, 0, 30, dir_timer);
    if (g_dir.timer) InterlockedIncrement(&g_refs);   // keeps the DLL loaded until the timer has run
  }
}
// Switched on (rtl) or off (to English). Returns true when the decision needs the line read through TSF.
static bool dir_switched(bool rtl) {
  if (!auto_direction_on()) return false;
  HWND h = GetFocus(); if (!h) return false;
  switch (box_kind(h)) {
    case BOX_PLAIN: if (GetWindowTextLengthW(h) == 0) dir_schedule(h, rtl); return false;
    case BOX_RICH: if (rich_line_empty(h)) dir_schedule(h, rtl); return false;
    default: return true;                                // read the line first (DirSession below)
  }
}
static bool is_line_end(WCHAR c) { return c == L'\r' || c == L'\n' || c == 0x0B || c == 0x0C || c == 0x07 || c == 0x2028 || c == 0x2029; }
// Reads the text around the cursor: is the line empty? (Word, browsers and other apps.)
class DirSession final : public ITfEditSession {
  LONG refs = 1; ITfContext *ctx; int act;
public:
  // act 1: switched on, an empty line is turned right-to-left. -1: switched off, an empty line is turned
  // left-to-right. 0: only remembered (after Enter), for when the line cannot be read at switch-off.
  DirSession(ITfContext *c, int a) : ctx(c), act(a) { ctx->AddRef(); }
  ~DirSession() { ctx->Release(); }
  STDMETHODIMP QueryInterface(REFIID riid, void **pp) override {
    if (riid == IID_IUnknown || riid == IID_ITfEditSession) { *pp = this; AddRef(); return S_OK; }
    *pp = nullptr; return E_NOINTERFACE;
  }
  STDMETHODIMP_(ULONG) AddRef() override { return InterlockedIncrement(&refs); }
  STDMETHODIMP_(ULONG) Release() override { LONG n = InterlockedDecrement(&refs); if (!n) delete this; return n; }
  STDMETHODIMP DoEditSession(TfEditCookie ec) override {
    TF_SELECTION sel; ULONG got = 0;
    if (FAILED(ctx->GetSelection(ec, TF_DEFAULT_SELECTION, 1, &sel, &got)) || got != 1) return E_FAIL;
    bool empty = true, have = false;
    for (int side = 0; side < 2 && empty; side++) {
      ITfRange *r = nullptr;
      if (FAILED(sel.range->Clone(&r))) { empty = false; break; }
      LONG moved = 0; WCHAR buf[40]; ULONG n = 0;
      if (side == 0) { r->Collapse(ec, TF_ANCHOR_START); r->ShiftStart(ec, -32, &moved, nullptr); }
      else { r->Collapse(ec, TF_ANCHOR_END); r->ShiftEnd(ec, 32, &moved, nullptr); }
      if (SUCCEEDED(r->GetText(ec, 0, buf, 32, &n))) {
        have = true;
        if (side == 0) { for (ULONG i = n; i-- > 0;) { if (is_line_end(buf[i])) break; empty = false; break; } }
        else { for (ULONG i = 0; i < n; i++) { if (is_line_end(buf[i])) break; empty = false; break; } }
      } else empty = false;
      r->Release();
    }
    sel.range->Release();
    empty = empty && have;
    dir_mark_empty(empty);
    if (empty && act) dir_schedule(GetFocus(), act > 0);
    return S_OK;
  }
};

// ---- The text service ----
class TextService final : public ITfTextInputProcessorEx_, public ITfKeyEventSink {
  LONG refs = 1;
  ITfThreadMgr *tm = nullptr;
  TfClientId cid = TF_CLIENTID_NULL;
  ITfContext *last = nullptr;          // where the suggestions were shown (for a click)
  Suggestions sug;
public:
  TextService() { InterlockedIncrement(&g_refs); }
  ~TextService() {
    if (sug.wnd) DestroyWindow(sug.wnd);
    if (sug.font) DeleteObject(sug.font);
    if (last) last->Release();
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
    tm = t; tm->AddRef(); cid = id;
    ITfKeystrokeMgr *km = nullptr;
    if (SUCCEEDED(tm->QueryInterface(IID_ITfKeystrokeMgr, (void **)&km))) {
      km->AdviseKeyEventSink(cid, static_cast<ITfKeyEventSink *>(this), TRUE);
      km->Release();
    }
    if (dir_switched(true)) read_line(1, TF_ES_ASYNCDONTCARE | TF_ES_READ);   // Word, browsers ...: read the line first
    return S_OK;
  }
  // Reads the line at the cursor in the focused text (see DirSession). Returns false when the app refused.
  bool read_line(int act, DWORD flags) {
    bool done = false;
    ITfDocumentMgr *dm = nullptr; ITfContext *ctx = nullptr;
    if (tm && SUCCEEDED(tm->GetFocus(&dm)) && dm) {
      if (SUCCEEDED(dm->GetTop(&ctx)) && ctx) {
        DirSession *ds = new (std::nothrow) DirSession(ctx, act);
        if (ds) {
          HRESULT hr = E_FAIL;
          done = SUCCEEDED(ctx->RequestEditSession(cid, ds, flags, &hr)) && SUCCEEDED(hr);
          ds->Release();
        }
        ctx->Release();
      }
      dm->Release();
    }
    return done;
  }
  STDMETHODIMP Deactivate() override {
    sug_hide(sug);
    // Back to English: an empty line starts from the left again. Word, browsers ...: read the line now; if the app
    // does not allow that here, use what is known from the last Enter (only if the cursor has not moved since).
    if (dir_switched(false) && !read_line(-1, TF_ES_SYNC | TF_ES_READ) && dir_still_on_empty_line())
      dir_schedule(GetFocus(), false);
    if (last) { last->Release(); last = nullptr; }
    if (tm) {
      ITfKeystrokeMgr *km = nullptr;
      if (SUCCEEDED(tm->QueryInterface(IID_ITfKeystrokeMgr, (void **)&km))) { km->UnadviseKeyEventSink(cid); km->Release(); }
      tm->Release(); tm = nullptr;
    }
    cid = TF_CLIENTID_NULL;
    return S_OK;
  }

  void session(ITfContext *ctx, WPARAM vk, uint32_t m, Mode md, DWORD flags, std::string choice = {}) {
    if (!ctx) return;
    if (ctx != last) { ctx->AddRef(); if (last) last->Release(); last = ctx; }
    EditSession *es = new (std::nothrow) EditSession(ctx, vk, m, md, &sug, this, std::move(choice));
    if (es) { HRESULT hr; ctx->RequestEditSession(cid, es, flags, &hr); es->Release(); }
  }
  void pick(int i) {
    if (i < 0 || i >= (int)sug.raw.size() || !last) return;
    session(last, 0, 0, PICK, TF_ES_ASYNCDONTCARE | TF_ES_READWRITE, sug.raw[i]);
  }

  // Keys that work the suggestion row. Returns true when the key belongs to the row.
  bool row_key(WPARAM vk, bool act, ITfContext *ctx) {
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
    if (act) sug.sel = -1;                 // any other key: leave the row and type as usual
    return false;
  }

  STDMETHODIMP OnSetFocus(BOOL) override { sug_hide(sug); return S_OK; }
  STDMETHODIMP OnTestKeyDown(ITfContext *ctx, WPARAM vk, LPARAM, BOOL *eaten) override {
    if (row_key(vk, false, ctx)) { *eaten = TRUE; return S_OK; }
    uint32_t m = 0; int a = classify(vk, &m);
    *eaten = (a == 1 || a == 2); return S_OK;
  }
  STDMETHODIMP OnKeyDown(ITfContext *ctx, WPARAM vk, LPARAM, BOOL *eaten) override {
    if (row_key(vk, true, ctx)) { *eaten = TRUE; return S_OK; }
    uint32_t m = 0; int a = classify(vk, &m);
    *eaten = (a == 1 || a == 2);
    switch (vk) {
      case VK_SHIFT: case VK_LSHIFT: case VK_RSHIFT: case VK_CONTROL: case VK_LCONTROL: case VK_RCONTROL:
      case VK_MENU: case VK_LMENU: case VK_RMENU: case VK_LWIN: case VK_RWIN: case VK_CAPITAL: break;
      default: dir_mark_empty(false);    // typing, arrows, Delete ...: the line is no longer known to be empty
    }
    if (a == 2 || a == 3) session(ctx, vk, m, a == 3 ? END_OF_LINE : KEY, TF_ES_SYNC | TF_ES_READWRITE);
    else if (vk != VK_BACK && vk != VK_SHIFT && vk != VK_RMENU && vk != VK_CAPITAL) sug_hide(sug);   // arrows, shortcuts ...
    return S_OK;
  }
  STDMETHODIMP OnTestKeyUp(ITfContext *, WPARAM, LPARAM, BOOL *eaten) override { *eaten = FALSE; return S_OK; }
  STDMETHODIMP OnKeyUp(ITfContext *ctx, WPARAM vk, LPARAM, BOOL *eaten) override {
    *eaten = FALSE;
    // After the app has deleted a character, the suggestions follow the shorter word.
    if (vk == VK_BACK) session(ctx, 0, 0, REFRESH, TF_ES_ASYNCDONTCARE | TF_ES_READ);
    if (vk == VK_RETURN && ctx) {        // a new line: read whether it is empty (Enter in the middle of a line is not)
      DirSession *ds = new (std::nothrow) DirSession(ctx, 0);
      if (ds) { HRESULT hr; ctx->RequestEditSession(cid, ds, TF_ES_ASYNCDONTCARE | TF_ES_READ, &hr); ds->Release(); }
    }
    return S_OK;
  }
  STDMETHODIMP OnPreservedKey(ITfContext *, REFGUID, BOOL *eaten) override { *eaten = FALSE; return S_OK; }
};
static void svc_pick(TextService *t, int i) { if (t) t->pick(i); }

// ---- COM class factory ----
class Factory : public IClassFactory {
public:
  STDMETHODIMP QueryInterface(REFIID riid, void **pp) override {
    if (riid == IID_IUnknown || riid == IID_IClassFactory) { *pp = this; return S_OK; }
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

// ---- Registration ----
static LANGID configured_langid() {
  DWORD v = 0, sz = sizeof v;
  if (RegGetValueW(HKEY_LOCAL_MACHINE, CONFIG_KEY, L"LangId", RRF_RT_REG_DWORD, nullptr, &v, &sz) == ERROR_SUCCESS && v) return (LANGID)v;
  return 0x0409;  // not set by Setup: English (United States), a language every Windows knows by name
}
static std::wstring guid_str(REFGUID g) { WCHAR b[64]; StringFromGUID2(g, b, 64); return b; }

static HRESULT register_com() {
  WCHAR path[MAX_PATH]; GetModuleFileNameW(g_inst, path, MAX_PATH);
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

static HRESULT register_tip(bool add) {
  HRESULT hr;
  ITfInputProcessorProfileMgr *pm = nullptr;
  hr = CoCreateInstance(CLSID_TF_InputProcessorProfiles, nullptr, CLSCTX_INPROC_SERVER, IID_ITfInputProcessorProfileMgr, (void **)&pm);
  if (FAILED(hr)) return hr;
  // Registered under all four transient numbers Windows may lend Rohingya (plus the number Setup found, if it is
  // another), so the keyboard is ready for every user of the PC. NOT switched on by default: a keyboard switched on
  // for a number no language owns is shown by Windows under a made-up "Private use (qaa-Latn)" language
  // (version 2.0.0). It IS switched on by default for the one number Setup chose: English (United States) 0x0409
  // (only if Windows refuses that, the keyboard's own language number). Being switched on by
  // default is what put 2.0.0 in every list on real PCs; 2.0.1-2.0.3 (all FALSE) were missing on real PCs.
  LANGID ids[6] = {0x2000, 0x2400, 0x2800, 0x2C00, 0x0409, configured_langid()};
  int n = (ids[5] == 0x2000 || ids[5] == 0x2400 || ids[5] == 0x2800 || ids[5] == 0x2C00 || ids[5] == 0x0409) ? 5 : 6;
  hr = S_OK;
  if (add) {
    WCHAR path[MAX_PATH]; GetModuleFileNameW(g_inst, path, MAX_PATH);
    for (int i = 0; i < n && SUCCEEDED(hr); i++)
      hr = pm->RegisterProfile(CLSID_RLI, ids[i], GUID_PROFILE, NAME, (ULONG)wcslen(NAME), path, (ULONG)wcslen(path), 0, nullptr, 0, ids[i] == ids[5] ? TRUE : FALSE, 0);
  } else {
    for (int i = 0; i < n; i++) pm->UnregisterProfile(CLSID_RLI, ids[i], GUID_PROFILE, 0);
  }
  pm->Release();
  if (FAILED(hr) && add) return hr;
  ITfCategoryMgr *cm = nullptr;
  if (SUCCEEDED(CoCreateInstance(CLSID_TF_CategoryMgr, nullptr, CLSCTX_INPROC_SERVER, IID_ITfCategoryMgr, (void **)&cm))) {
    const GUID cats[] = {GUID_TFCAT_TIP_KEYBOARD, TIPCAP_IMMERSIVESUPPORT, TIPCAP_SYSTRAYSUPPORT};
    for (const GUID &c : cats) {
      if (add) cm->RegisterCategory(CLSID_RLI, c, CLSID_RLI); else cm->UnregisterCategory(CLSID_RLI, c, CLSID_RLI);
    }
    cm->Release();
  }
  return S_OK;
}

extern "C" {
BOOL WINAPI DllMain(HINSTANCE h, DWORD why, LPVOID) {
  if (why == DLL_PROCESS_ATTACH) { g_inst = h; DisableThreadLibraryCalls(h); }
  return TRUE;
}
STDAPI DllGetClassObject(REFCLSID clsid, REFIID riid, void **pp) {
  if (clsid != CLSID_RLI) { *pp = nullptr; return CLASS_E_CLASSNOTAVAILABLE; }
  return g_factory.QueryInterface(riid, pp);
}
STDAPI DllCanUnloadNow() { return g_refs == 0 ? S_OK : S_FALSE; }
STDAPI DllRegisterServer() {
  HRESULT hr = register_com();
  if (SUCCEEDED(hr)) hr = register_tip(true);
  return hr;
}
STDAPI DllUnregisterServer() {
  register_tip(false);
  RegDeleteTreeW(HKEY_LOCAL_MACHINE, (L"Software\\Classes\\CLSID\\" + guid_str(CLSID_RLI)).c_str());
  return S_OK;
}
}
