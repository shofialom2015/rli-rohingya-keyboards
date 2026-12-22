// Real Windows typing test for RLI Rohingya Phonetic (run after the installer, on Windows 10/11).
// Turns the RLI keyboard on for this program, types real key presses (SendInput) into a Win32 edit box
// and compares the text with the layout. Exit code 0 = PASS.
// Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute.
// Build: see .github/workflows/desktop-keyboards.yml
#define WIN32_LEAN_AND_MEAN
#include <windows.h>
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
static void key(WORD vk, bool up) {
  INPUT in = {}; in.type = INPUT_KEYBOARD; in.ki.wVk = vk; in.ki.wScan = (WORD)MapVirtualKeyW(vk, MAPVK_VK_TO_VSC);
  if (up) in.ki.dwFlags |= KEYEVENTF_KEYUP;
  if (vk == VK_RMENU || vk == VK_RCONTROL) in.ki.dwFlags |= KEYEVENTF_EXTENDEDKEY;
  SendInput(1, &in, sizeof in); pump(40);
}
static void tap(WORD vk, std::vector<WORD> held = {}) {
  for (WORD h : held) key(h, false);
  key(vk, false); key(vk, true);
  for (auto it = held.rbegin(); it != held.rend(); ++it) key(*it, true);
}

int main() {
  CoInitializeEx(nullptr, COINIT_APARTMENTTHREADED);
  DWORD lang = 0x2000, sz = sizeof lang;
  RegGetValueW(HKEY_LOCAL_MACHINE, L"Software\\Rohingya Language Institute\\RLI Rohingya Phonetic", L"LangId",
               RRF_RT_REG_DWORD, nullptr, &lang, &sz);
  HWND w = CreateWindowExW(0, L"EDIT", L"", WS_OVERLAPPEDWINDOW | WS_VSCROLL | WS_VISIBLE | ES_MULTILINE | ES_WANTRETURN,
                           100, 100, 600, 300, nullptr, nullptr, GetModuleHandleW(nullptr), nullptr);
  ShowWindow(w, SW_SHOW); SetForegroundWindow(w); SetFocus(w); pump(500);
  ITfInputProcessorProfileMgr *pm = nullptr;
  HRESULT hr = CoCreateInstance(CLSID_TF_InputProcessorProfiles, nullptr, CLSCTX_INPROC_SERVER,
                                IID_ITfInputProcessorProfileMgr, (void **)&pm);
  if (SUCCEEDED(hr)) hr = pm->ActivateProfile(TF_PROFILETYPE_INPUTPROCESSOR, (LANGID)lang, CLSID_RLI, GUID_PROFILE, nullptr,
                                              TF_IPPMF_FORPROCESS | TF_IPPMF_DONTCARECURRENTINPUTLANGUAGE);
  printf("activate profile (lang %04lX): 0x%08lX\n", lang, (unsigned long)hr);
  pump(500); SetFocus(w); pump(300);
  // The box was empty when the keyboard was switched on, so it should now start from the right (auto direction).
  LONG_PTR ex = GetWindowLongPtrW(w, GWL_EXSTYLE);
  printf("auto direction: box is %s\n", (ex & WS_EX_RTLREADING) ? "right-to-left (OK)" : "left-to-right (auto direction off or not applied)");
  // Same keys as the Linux IBus test
  tap('X');                                   // Sha
  tap('B'); tap(VK_SPACE);                    // Ba + space -> Ba Sakin space
  tap('K'); tap('A'); tap('E', {VK_SHIFT});   // Ka, vowel A, Tela
  tap(VK_SPACE); tap('U', {VK_SHIFT});        // space; Shift+U types nothing
  tap('1', {VK_RMENU});                       // AltGr+1 -> English 1
  tap(VK_OEM_4, {VK_RMENU, VK_SHIFT});        // AltGr+Shift+[ -> {
  tap(VK_OEM_4);                              // [ key -> ] (mirrored like Urdu)
  tap('3'); tap(VK_OEM_PERIOD); tap('S');     // Rohingya 3, full stop, Sa
  tap(VK_RETURN);                             // Enter -> Sakin added before the new line
  tap(VK_NUMPAD7);                            // number pad 7 -> Rohingya 7
  tap(VK_SPACE); tap('K');                    // word suggestions for Ka appear under the cursor
  tap(VK_UP); tap(VK_RIGHT); tap(VK_RETURN);  // Up arrow into the row, Right to the 2nd word, Enter picks it
  pump(500);
  wchar_t buf[512] = {}; GetWindowTextW(w, buf, 511);
  std::wstring got(buf);
  std::wstring want = L"\U00010D10\U00010D01\U00010D22 \U00010D11\U00010D1D\U00010D25 1{]\U00010D33\u06D4\U00010D0F\U00010D22\r\n\U00010D37"
                     L" \U00010D11\U00010D1D\U00010D15\U00010D1F\U00010D15\U00010D1E ";  // 2nd suggestion, same as Linux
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
