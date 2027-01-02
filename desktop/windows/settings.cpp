// Rohingya Phonetic Keyboard Settings: the small settings window in the Start menu.
// Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute.
// Two switches, saved for the current user only (the keyboard reads them as you type, no restart needed):
//   HKCU\Software\Rohingya Language Institute\RLI Rohingya Phonetic  Suggestions (DWORD), AutoDirection (DWORD)
// No network code; nothing typed is read here.
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <shellapi.h>
#include <commctrl.h>
#include <string>

static const wchar_t KEY[] = L"Software\\Rohingya Language Institute\\RLI Rohingya Phonetic";
enum { ID_SUG = 101, ID_DIR, ID_LANG, ID_GUIDE, ID_SITE, ID_CLOSE };
static HFONT g_font, g_title, g_small;
static HICON g_logo;
static int g_dpi = 96;
static int S(int v) { return MulDiv(v, g_dpi, 96); }

static bool get(const wchar_t *name) {
  DWORD v = 1, sz = sizeof v;
  if (RegGetValueW(HKEY_CURRENT_USER, KEY, name, RRF_RT_REG_DWORD, nullptr, &v, &sz) != ERROR_SUCCESS) return true;
  return v != 0;
}
static void set(const wchar_t *name, bool on) {
  HKEY k;
  if (RegCreateKeyExW(HKEY_CURRENT_USER, KEY, 0, nullptr, 0, KEY_SET_VALUE, nullptr, &k, nullptr) == ERROR_SUCCESS) {
    DWORD v = on ? 1 : 0;
    RegSetValueExW(k, name, 0, REG_DWORD, (const BYTE *)&v, sizeof v);
    RegCloseKey(k);
  }
}
static std::wstring here(const wchar_t *file) {
  wchar_t p[MAX_PATH]; DWORD n = GetModuleFileNameW(nullptr, p, MAX_PATH);
  std::wstring s(p, n); size_t c = s.find_last_of(L'\\');
  return (c == std::wstring::npos ? L"" : s.substr(0, c + 1)) + file;
}
static HWND add(HWND parent, const wchar_t *cls, const wchar_t *text, DWORD style, int x, int y, int w, int h, int id, HFONT f) {
  HWND c = CreateWindowExW(0, cls, text, WS_CHILD | WS_VISIBLE | style, S(x), S(y), S(w), S(h), parent,
                           (HMENU)(INT_PTR)id, GetModuleHandleW(nullptr), nullptr);
  SendMessageW(c, WM_SETFONT, (WPARAM)f, TRUE);
  return c;
}

static LRESULT CALLBACK proc(HWND h, UINT m, WPARAM w, LPARAM l) {
  switch (m) {
    case WM_CREATE: {
      add(h, L"STATIC", L"Rohingya Phonetic Keyboard", SS_LEFT, 84, 20, 400, 30, 0, g_title);
      add(h, L"STATIC", L"Designed, developed, and built by Shofi Alom", SS_LEFT, 84, 50, 400, 20, 0, g_font);
      add(h, L"BUTTON", L"Typing", BS_GROUPBOX, 20, 88, 480, 118, 0, g_font);
      HWND a = add(h, L"BUTTON", L"Show word suggestions while I type", BS_AUTOCHECKBOX | WS_TABSTOP, 36, 112, 450, 24, ID_SUG, g_font);
      HWND b = add(h, L"BUTTON", L"Start Rohingya lines on the right, English lines on the left",
                   BS_AUTOCHECKBOX | WS_TABSTOP, 36, 140, 456, 24, ID_DIR, g_font);
      add(h, L"STATIC", L"Applies when you switch keyboards on an empty line. Lines with text are never moved.",
          SS_LEFT, 54, 166, 436, 36, 0, g_small);
      SendMessageW(a, BM_SETCHECK, get(L"Suggestions") ? BST_CHECKED : BST_UNCHECKED, 0);
      SendMessageW(b, BM_SETCHECK, get(L"AutoDirection") ? BST_CHECKED : BST_UNCHECKED, 0);
      add(h, L"BUTTON", L"How to type", BS_GROUPBOX, 20, 216, 480, 128, 0, g_font);
      add(h, L"STATIC",
          L"Press the Windows key + Space and choose Rohingya.\r\n"
          L"Right Alt types English. Sakin is added at the end of a word.\r\n"
          L"Change a line's direction yourself: Ctrl + Right Shift (right to left), Ctrl + Left Shift (left to right).",
          SS_LEFT, 36, 238, 456, 100, 0, g_font);
      add(h, L"BUTTON", L"Language settings", BS_PUSHBUTTON | WS_TABSTOP, 20, 358, 150, 30, ID_LANG, g_font);
      add(h, L"BUTTON", L"Guide", BS_PUSHBUTTON | WS_TABSTOP, 180, 358, 90, 30, ID_GUIDE, g_font);
      add(h, L"BUTTON", L"Website", BS_PUSHBUTTON | WS_TABSTOP, 280, 358, 90, 30, ID_SITE, g_font);
      add(h, L"BUTTON", L"Close", BS_DEFPUSHBUTTON | WS_TABSTOP, 410, 358, 90, 30, ID_CLOSE, g_font);
      add(h, L"STATIC", L"Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute.",
          SS_LEFT, 20, 400, 480, 36, 0, g_small);
      add(h, L"STATIC", L"Word list: Shofi Alom, in collaboration with the Rohingya National Education Board (RNEB).",
          SS_LEFT, 20, 438, 480, 36, 0, g_small);
      add(h, L"STATIC", L"www.shofialom.com  \x00B7  www.rohingyalanguageinstitute.org", SS_LEFT, 20, 476, 480, 20, 0, g_small);
      add(h, L"STATIC", L"\x00A9 2026 Shofi Alom, Founder of the Rohingya Language Institute", SS_LEFT, 20, 498, 480, 20, 0, g_small);
      return 0;
    }
    case WM_PAINT: {
      PAINTSTRUCT ps; HDC dc = BeginPaint(h, &ps);
      DrawIconEx(dc, S(20), S(18), g_logo, S(52), S(52), 0, nullptr, DI_NORMAL);
      EndPaint(h, &ps); return 0;
    }
    case WM_CTLCOLORSTATIC: {
      SetBkMode((HDC)w, TRANSPARENT);
      return (LRESULT)GetSysColorBrush(COLOR_WINDOW);
    }
    case WM_COMMAND:
      switch (LOWORD(w)) {
        case ID_SUG: set(L"Suggestions", SendMessageW((HWND)l, BM_GETCHECK, 0, 0) == BST_CHECKED); break;
        case ID_DIR: set(L"AutoDirection", SendMessageW((HWND)l, BM_GETCHECK, 0, 0) == BST_CHECKED); break;
        case ID_LANG: ShellExecuteW(h, L"open", L"ms-settings:regionlanguage", nullptr, nullptr, SW_SHOWNORMAL); break;
        case ID_GUIDE: ShellExecuteW(h, L"open", here(L"README-WINDOWS.txt").c_str(), nullptr, nullptr, SW_SHOWNORMAL); break;
        case ID_SITE: ShellExecuteW(h, L"open", L"https://www.rohingyalanguageinstitute.org", nullptr, nullptr, SW_SHOWNORMAL); break;
        case ID_CLOSE: case IDCANCEL: DestroyWindow(h); break;
      }
      return 0;
    case WM_DESTROY: PostQuitMessage(0); return 0;
  }
  return DefWindowProcW(h, m, w, l);
}

// "--ensure-language": started at every sign-in (HKLM Run, set by Setup). For a user who does not have Rohingya
// with Rohingya Phonetic Keyboard yet (for example another user of the PC), it runs add-language.ps1 -User once,
// hidden, with that user's own rights. Afterwards it only reads one registry value and exits.
static int ensure_language() {
  DWORD v = 0, sz = sizeof v;
  if (RegGetValueW(HKEY_CURRENT_USER, KEY, L"LanguageReady", RRF_RT_REG_DWORD, nullptr, &v, &sz) == ERROR_SUCCESS && v == 1) return 0;
  WCHAR exe[MAX_PATH]; GetModuleFileNameW(nullptr, exe, MAX_PATH);
  std::wstring dir = exe; dir = dir.substr(0, dir.find_last_of(L'\\'));
  WCHAR sys[MAX_PATH]; GetSystemDirectoryW(sys, MAX_PATH);
  std::wstring cmd = L"\"" + std::wstring(sys) + L"\\WindowsPowerShell\\v1.0\\powershell.exe\" -NoProfile -NonInteractive "
                     L"-ExecutionPolicy Bypass -WindowStyle Hidden -File \"" + dir + L"\\add-language.ps1\" -Dir \"" + dir + L"\" -User";
  STARTUPINFOW si = {sizeof si}; si.dwFlags = STARTF_USESHOWWINDOW; si.wShowWindow = SW_HIDE;
  PROCESS_INFORMATION pi = {};
  if (!CreateProcessW(nullptr, &cmd[0], nullptr, nullptr, FALSE, CREATE_NO_WINDOW, nullptr, dir.c_str(), &si, &pi)) return 1;
  WaitForSingleObject(pi.hProcess, 120000);
  DWORD code = 1; GetExitCodeProcess(pi.hProcess, &code);
  CloseHandle(pi.hThread); CloseHandle(pi.hProcess);
  return (int)code;
}

int WINAPI wWinMain(HINSTANCE inst, HINSTANCE, PWSTR args, int show) {
#ifdef ENSURE_ONLY
  (void)args; (void)inst; (void)show;
  return ensure_language();
#else
  if (args && wcsstr(args, L"--ensure-language")) return ensure_language();
  // One window only: a second start brings the open one to the front.
  HWND open = FindWindowW(L"RLIRohingyaPhoneticSettings", nullptr);
  if (open) { ShowWindow(open, SW_RESTORE); SetForegroundWindow(open); return 0; }
  INITCOMMONCONTROLSEX icc = {sizeof icc, ICC_STANDARD_CLASSES}; InitCommonControlsEx(&icc);
  HDC sc = GetDC(nullptr); g_dpi = GetDeviceCaps(sc, LOGPIXELSY); ReleaseDC(nullptr, sc);
  if (g_dpi < 96) g_dpi = 96;
  g_font = CreateFontW(-S(15), 0, 0, 0, FW_NORMAL, 0, 0, 0, DEFAULT_CHARSET, 0, 0, CLEARTYPE_QUALITY, 0, L"Segoe UI");
  g_small = CreateFontW(-S(13), 0, 0, 0, FW_NORMAL, 0, 0, 0, DEFAULT_CHARSET, 0, 0, CLEARTYPE_QUALITY, 0, L"Segoe UI");
  g_title = CreateFontW(-S(22), 0, 0, 0, FW_SEMIBOLD, 0, 0, 0, DEFAULT_CHARSET, 0, 0, CLEARTYPE_QUALITY, 0, L"Segoe UI");
  g_logo = (HICON)LoadImageW(inst, MAKEINTRESOURCEW(1), IMAGE_ICON, S(52), S(52), 0);
  WNDCLASSEXW wc = {}; wc.cbSize = sizeof wc; wc.lpfnWndProc = proc; wc.hInstance = inst;
  wc.hIcon = LoadIconW(inst, MAKEINTRESOURCEW(1)); wc.hIconSm = wc.hIcon;
  wc.hCursor = LoadCursor(nullptr, IDC_ARROW); wc.hbrBackground = GetSysColorBrush(COLOR_WINDOW);
  wc.lpszClassName = L"RLIRohingyaPhoneticSettings";
  RegisterClassExW(&wc);
  RECT r = {0, 0, S(520), S(530)};
  DWORD style = WS_OVERLAPPED | WS_CAPTION | WS_SYSMENU | WS_MINIMIZEBOX;
  AdjustWindowRect(&r, style, FALSE);
  HWND h = CreateWindowExW(WS_EX_CONTROLPARENT, wc.lpszClassName, L"Rohingya Phonetic Keyboard Settings", style,
                           CW_USEDEFAULT, CW_USEDEFAULT, r.right - r.left, r.bottom - r.top, nullptr, nullptr, inst, nullptr);
  ShowWindow(h, show); UpdateWindow(h);
  MSG msg;
  while (GetMessageW(&msg, nullptr, 0, 0) > 0) {
    if (!IsDialogMessageW(h, &msg)) { TranslateMessage(&msg); DispatchMessageW(&msg); }
  }
  return 0;
#endif
}
