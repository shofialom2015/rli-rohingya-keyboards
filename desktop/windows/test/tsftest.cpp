// Real Windows typing test for Rohingya Phonetic Keyboard (run after the installer, on Windows 10/11).
// Turns the RLI keyboard on for this program, types real key presses (SendInput) into a Win32 edit box
// and compares the text with the frozen layout. Exit code 0 = PASS.
// Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute. Build: see .github/workflows/windows-tests.yml
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <richedit.h>
#include <msctf.h>
#include <cstdio>
#include <string>
#include <vector>
#ifndef TF_IPPMF_FORPROCESS
#define TF_IPPMF_FORPROCESS 0x10000000
#endif
#ifndef TF_IPPMF_DONTCARECURRENTINPUTLANGUAGE
#define TF_IPPMF_DONTCARECURRENTINPUTLANGUAGE 0x00000004
#endif

static const CLSID CLSID_RLI = {0xb9d4760f, 0x4c07, 0x44e5, {0x86, 0xc5, 0x54, 0xb7, 0x83, 0xa9, 0x42, 0xd2}};
static const GUID GUID_PROFILE = {0x0bf6e755, 0x2b23, 0x405a, {0x9a, 0xd0, 0x88, 0x5b, 0x66, 0x36, 0xa4, 0xab}};

static void pump(int ms) {
  DWORD end = GetTickCount() + ms; MSG m;
  while ((int)(end - GetTickCount()) > 0) {
    while (PeekMessageW(&m, nullptr, 0, 0, PM_REMOVE)) { TranslateMessage(&m); DispatchMessageW(&m); }
    Sleep(5);
  }
}
static int g_keys_sent = 0, g_keys_taken = 0;   // key events handed to Windows, and how many it accepted
static void key(WORD vk, bool up) {
  INPUT in = {}; in.type = INPUT_KEYBOARD; in.ki.wVk = vk; in.ki.wScan = (WORD)MapVirtualKeyW(vk, MAPVK_VK_TO_VSC);
  if (up) in.ki.dwFlags |= KEYEVENTF_KEYUP;
  if (vk == VK_RMENU || vk == VK_RCONTROL) in.ki.dwFlags |= KEYEVENTF_EXTENDEDKEY;
  g_keys_sent++; g_keys_taken += SendInput(1, &in, sizeof in); pump(40);
}
static void tap(WORD vk, std::vector<WORD> held = {}) {
  for (WORD h : held) key(h, false);
  key(vk, false); key(vk, true);
  for (auto it = held.rbegin(); it != held.rend(); ++it) key(*it, true);
}

// "--load <file>": loads a keyboard file (or the Arm forwarder) into this program the way Windows does for a text
// service, asks it for its class and prints each step. It shows whether a program of this kind (x64 or ARM64) is
// led to a working keyboard file.
static int load_only(const wchar_t *file, bool system32_only = false) {
#if defined(__aarch64__)
  const char *kind = "ARM64";
#elif defined(__x86_64__)
  const char *kind = "x64";
#else
  const char *kind = "32-bit";
#endif
  printf("LOAD | program kind: %s | file: %ls\n", kind, file);
  // "--load-system32": the program first limits where Windows looks for the files a file needs to System32 alone,
  // as hardened programs of Windows do (the search of the Start menu and Settings may be among them). A forwarder
  // leads to its keyboard file by name only, so under this limit that file may not be found (question of run 28,
  // 1 Jan 2027: on Windows on Arm the keyboard stayed off in both those programs, and came on in every other one).
  if (system32_only) printf("LOAD | search limited to System32: %s\n", SetDefaultDllDirectories(LOAD_LIBRARY_SEARCH_SYSTEM32) ? "yes" : "NO");
  HMODULE m = system32_only ? LoadLibraryExW(file, nullptr, 0) : LoadLibraryExW(file, nullptr, LOAD_WITH_ALTERED_SEARCH_PATH);
  if (!m) { printf("LOAD | LoadLibrary failed, error %lu\n", GetLastError()); return 1; }
  wchar_t real[MAX_PATH] = L""; GetModuleFileNameW(m, real, MAX_PATH);
  printf("LOAD | loaded; Windows names the module %ls\n", real);
  typedef HRESULT(STDAPICALLTYPE * GetClass)(REFCLSID, REFIID, void **);
  GetClass get = (GetClass)(void *)GetProcAddress(m, "DllGetClassObject");
  if (!get) { printf("LOAD | DllGetClassObject not found, error %lu\n", GetLastError()); return 1; }
  IUnknown *factory = nullptr;
  HRESULT hr = get(CLSID_RLI, IID_IClassFactory, (void **)&factory);
  printf("LOAD | DllGetClassObject: 0x%08lX, class object %s\n", (unsigned long)hr, factory ? "given" : "none");
  if (factory) factory->Release();
  return SUCCEEDED(hr) && factory ? 0 : 1;
}

int wmain(int argc, wchar_t **argv) {
  if (argc == 3 && wcscmp(argv[1], L"--load") == 0) return load_only(argv[2]);
  if (argc == 3 && wcscmp(argv[1], L"--load-system32") == 0) return load_only(argv[2], true);
  const bool rich = argc == 2 && wcscmp(argv[1], L"--rich") == 0;   // a formatted RichEdit box that already holds English
  CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);
  DWORD lang = 0x2000, sz = sizeof lang;
  RegGetValueW(HKEY_LOCAL_MACHINE, L"Software\\Rohingya Language Institute\\RLI Rohingya Phonetic", L"LangId",
               RRF_RT_REG_DWORD, nullptr, &lang, &sz);
  // The keyboard stands under the number Windows lent this person's Rohingya language, which need not be the
  // machine-wide one: the language entry that lists the keyboard gives it.
  HKEY profiles = nullptr;
  if (RegOpenKeyExW(HKEY_CURRENT_USER, L"Control Panel\\International\\User Profile", 0, KEY_READ, &profiles) == ERROR_SUCCESS) {
    wchar_t tag[128]; DWORD found = 0;
    for (DWORD i = 0; !found; i++) {
      DWORD n = 128;
      if (RegEnumKeyExW(profiles, i, tag, &n, nullptr, nullptr, nullptr, nullptr) != ERROR_SUCCESS) break;
      HKEY entry = nullptr;
      if (RegOpenKeyExW(profiles, tag, 0, KEY_READ, &entry) != ERROR_SUCCESS) continue;
      wchar_t value[256];
      for (DWORD j = 0; !found; j++) {
        DWORD m = 256;
        if (RegEnumValueW(entry, j, value, &m, nullptr, nullptr, nullptr, nullptr) != ERROR_SUCCESS) break;
        if (m > 5 && value[4] == L':' && _wcsnicmp(value + 5, L"{B9D4760F-4C07-44E5-86C5-54B783A942D2}", 38) == 0) {
          value[4] = 0; found = wcstoul(value, nullptr, 16);
        }
      }
      RegCloseKey(entry);
      if (found) { printf("keyboard listed under [%ls], number %04lX\n", tag, found); lang = found; }
    }
    RegCloseKey(profiles);
  }
  if (rich && !LoadLibraryW(L"Msftedit.dll")) { printf("WINDOWS RICH BOX FONT TEST: NOT MADE (no RichEdit on this machine)\n"); return 3; }
  HWND w = CreateWindowExW(0, rich ? L"RICHEDIT50W" : L"EDIT", L"", WS_OVERLAPPEDWINDOW | WS_VSCROLL | WS_VISIBLE | ES_MULTILINE | ES_WANTRETURN,
                           100, 100, 600, 300, nullptr, nullptr, GetModuleHandleW(nullptr), nullptr);
  if (rich) SendMessageW(w, EM_REPLACESEL, FALSE, (LPARAM)L"abc ");
  ShowWindow(w, SW_SHOW); SetForegroundWindow(w); SetFocus(w); pump(500);
  ITfInputProcessorProfileMgr *pm = nullptr;
  HRESULT hr = CoCreateInstance(CLSID_TF_InputProcessorProfiles, nullptr, CLSCTX_INPROC_SERVER,
                                IID_ITfInputProcessorProfileMgr, (void **)&pm);
  if (SUCCEEDED(hr)) hr = pm->ActivateProfile(TF_PROFILETYPE_INPUTPROCESSOR, (LANGID)lang, CLSID_RLI, GUID_PROFILE, nullptr,
                                              TF_IPPMF_FORPROCESS | TF_IPPMF_DONTCARECURRENTINPUTLANGUAGE);
  printf("activate profile (lang %04lX): 0x%08lX\n", lang, (unsigned long)hr);
  pump(500); SetFocus(w); pump(300);
  // Key presses go to the window in front. If another window holds that place (a first-run screen of Windows, for
  // example), the box receives nothing; the log names the window in front so that such a run is told apart from a
  // keyboard fault.
  for (int attempt = 0; attempt < 3; attempt++) {
    HWND front = GetForegroundWindow();
    wchar_t cls[128] = L"", title[128] = L"";
    if (front) { GetClassNameW(front, cls, 128); GetWindowTextW(front, title, 128); }
    printf("window in front: %s (class [%ls], title [%ls])\n", front == w ? "the test box" : front ? "ANOTHER window" : "none", cls, title);
    if (front == w) break;
    if (front) {
      // Which program holds the front: named in the log, so that the machine's own first-run windows are recognised.
      DWORD pid = 0; GetWindowThreadProcessId(front, &pid);
      wchar_t image[MAX_PATH] = L""; DWORD len = MAX_PATH;
      HANDLE proc = pid ? OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION, FALSE, pid) : nullptr;
      if (proc) { QueryFullProcessImageNameW(proc, 0, image, &len); CloseHandle(proc); }
      printf("window in front belongs to process %lu [%ls]\n", pid, image);
    }
    if (attempt == 2) {
      // Not a result about the keyboard: the test could not be made on this machine as it stands.
      printf("WINDOWS TSF TYPING TEST: NOT MADE (another window stays in front of the test box)\n");
      return 3;
    }
    // One try to come to the front the way a program may: joined to the input of the window in front.
    const DWORD theirs = front ? GetWindowThreadProcessId(front, nullptr) : 0, mine = GetCurrentThreadId();
    if (theirs && theirs != mine) AttachThreadInput(mine, theirs, TRUE);
    BringWindowToTop(w); SetForegroundWindow(w); SetFocus(w);
    if (theirs && theirs != mine) AttachThreadInput(mine, theirs, FALSE);
    pump(500);
    // Second try: the other window is set aside (minimised, not closed), then the box comes to the front.
    if (attempt == 1 && front && GetForegroundWindow() != w) {
      ShowWindowAsync(front, SW_MINIMIZE); pump(1000);
      BringWindowToTop(w); SetForegroundWindow(w); SetFocus(w); pump(500);
    }
  }
  if (rich) {
    // Ka, vowel A, space, then English 1 with right Alt: which font did the box give each of them?
    tap('K'); tap('A'); tap(VK_SPACE); tap('1', {VK_RMENU});
    pump(500);
    auto face = [&](LONG from, LONG to) {
      CHARRANGE r = {from, to}; SendMessageW(w, EM_EXSETSEL, 0, (LPARAM)&r);
      CHARFORMAT2W f = {}; f.cbSize = sizeof f;
      const LRESULT mask = SendMessageW(w, EM_GETCHARFORMAT, SCF_SELECTION, (LPARAM)&f);
      return std::wstring((mask & CFM_FACE) ? L"" : L"(mixed) ") + f.szFaceName;
    };
    GETTEXTLENGTHEX len = {GTL_NUMCHARS, 1200};
    const LONG units = (LONG)SendMessageW(w, EM_GETTEXTLENGTHEX, (WPARAM)&len, 0);
    wchar_t text[64] = {}; GETTEXTEX get = {sizeof text, 0, 1200, nullptr, nullptr};
    SendMessageW(w, EM_GETTEXTEX, (WPARAM)&get, (LPARAM)text);
    printf("rich box holds %ld units:", units); for (const wchar_t *c = text; *c; c++) printf(" %04X", (unsigned)*c); printf("\n");
    // Expected: "abc " then Ka and A (two units each), Sakin rules aside, a space and the digit 1 at the end.
    const bool typed = units >= 10 && text[4] == 0xD803 && text[units - 1] == L'1';
    const std::wstring before = face(0, 3), letters = face(4, 8), digit = face(units - 1, units);
    printf("English before: [%ls]; Rohingya letters: [%ls]; English 1 after: [%ls]\n", before.c_str(), letters.c_str(), digit.c_str());
    const bool ok = typed && letters == L"RLI Sans" && before != L"RLI Sans" && digit != L"RLI Sans";
    printf("WINDOWS RICH BOX FONT TEST: %s\n", !typed ? "NOT MADE (the letters did not reach the box)" : ok ? "PASS" : "FAIL");
    if (pm) pm->Release();
    DestroyWindow(w); CoUninitialize();
    return !typed ? 3 : ok ? 0 : 1;
  }
  // The box was empty when the keyboard was switched on, so it should now start from the right (auto direction).
  LONG_PTR ex = GetWindowLongPtrW(w, GWL_EXSTYLE);
  printf("auto direction: box is %s\n", (ex & WS_EX_RTLREADING) ? "right-to-left (OK)" : "left-to-right (auto direction off or not applied)");
  // Same keys as the Linux IBus test
  tap('X');                                   // Sha
  tap('A'); tap('B'); tap(VK_SPACE);          // vowel A, Ba + space -> Sakin added after Ba
  tap('K'); tap('A'); tap('F', {VK_SHIFT});   // Ka, vowel A, Tela
  tap(VK_SPACE); tap('U', {VK_SHIFT});        // space; Shift+U types nothing
  tap('1', {VK_RMENU});                       // AltGr+1 -> English 1
  tap(VK_OEM_4, {VK_RMENU, VK_SHIFT});        // AltGr+Shift+[ -> {
  tap(VK_OEM_4);                              // [ key -> ] (mirrored)
  tap('3'); tap(VK_OEM_PERIOD);               // Rohingya 3, full stop
  tap('A'); tap('S');                         // vowel A, Sa
  tap(VK_RETURN);                             // Enter -> Sakin added before the new line
  tap(VK_NUMPAD7);                            // number pad 7 -> Rohingya 7
  tap(VK_SPACE); tap('K');                    // suggestions for Ka appear under the cursor (test word list)
  tap(VK_UP); tap(VK_RIGHT); tap(VK_RETURN);  // Up arrow into the row, Right to the 2nd word, Enter picks it
  pump(500);
  wchar_t buf[512] = {}; GetWindowTextW(w, buf, 511);
  std::wstring got(buf);
  std::wstring want = L"\U00010D10\U00010D1D\U00010D01\U00010D22 \U00010D11\U00010D1D\U00010D25 1{]\U00010D33\u06D4\U00010D1D\U00010D0F\U00010D22\r\n\U00010D37"
                     L" \U00010D11\U00010D1D\U00010D0E\U00010D1F\U00010D0E\U00010D1F ";  // the 2nd made-up word of tests/test-words.txt
  {
    HWND front = GetForegroundWindow();
    wchar_t cls[128] = L"", title[128] = L"";
    if (front) { GetClassNameW(front, cls, 128); GetWindowTextW(front, title, 128); }
    printf("window in front at the end: %s (class [%ls], title [%ls])\n", front == w ? "the test box" : front ? "ANOTHER window" : "none", cls, title);
  }
  printf("key events accepted by Windows: %d of %d; the box holds %d units, the design has %d\n", g_keys_taken, g_keys_sent, (int)got.size(), (int)want.size());
  printf("got :"); for (wchar_t c : got) printf(" %04X", (unsigned)c); printf("\n");
  printf("want:"); for (wchar_t c : want) printf(" %04X", (unsigned)c); printf("\n");
  bool ok = got == want;
  // Real picture of the window as proof (tsftest.bmp next to the program)
  {
    SendMessageW(w, WM_SETFONT, (WPARAM)CreateFontW(-40, 0, 0, 0, FW_NORMAL, 0, 0, 0, DEFAULT_CHARSET, 0, 0, CLEARTYPE_QUALITY, 0,
                 L"RLI Sans"), TRUE);
    pump(400);
    RECT rc; GetWindowRect(w, &rc); int W = rc.right - rc.left, Hh = rc.bottom - rc.top;
    HDC sdc = GetDC(nullptr), mdc = CreateCompatibleDC(sdc); HBITMAP bmp = CreateCompatibleBitmap(sdc, W, Hh);
    SelectObject(mdc, bmp); PrintWindow(w, mdc, 0);
    BITMAPINFOHEADER bi = {sizeof bi, W, Hh, 1, 24, BI_RGB};
    int stride = ((W * 3 + 3) & ~3); std::vector<BYTE> px(stride * Hh);
    GetDIBits(mdc, bmp, 0, Hh, px.data(), (BITMAPINFO *)&bi, DIB_RGB_COLORS);
    BITMAPFILEHEADER bf = {0x4D42, (DWORD)(sizeof bf + sizeof bi + px.size()), 0, 0, sizeof bf + sizeof bi};
    FILE *f = fopen("tsftest.bmp", "wb");
    if (f) { fwrite(&bf, sizeof bf, 1, f); fwrite(&bi, sizeof bi, 1, f); fwrite(px.data(), 1, px.size(), f); fclose(f); }
    DeleteObject(bmp); DeleteDC(mdc); ReleaseDC(nullptr, sdc);
  }
  printf("WINDOWS TSF TYPING TEST: %s\n", ok ? "PASS" : "FAIL");
  if (pm) pm->Release();
  DestroyWindow(w); CoUninitialize();
  return ok ? 0 : 1;
}
