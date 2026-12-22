// RLI Rohingya Phonetic: puts the keyboard in the signed-in person's Windows keyboard list (Windows key + Space)
// and checks that it is really there. Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute.
//
// Why this program exists: on real PCs, Setup 2.0.1 to 2.0.3 finished but the keyboard was not in
// the list. Those versions relied on PowerShell (Set-WinUserLanguageList) alone. This program uses Windows' own
// functions from input.dll instead, the same ones other keyboard makers use:
//   InstallLayoutOrTip       adds a keyboard to the current person's list
//   EnumEnabledLayoutOrTip   lists the keyboards that are switched on, so the result can be checked
// Order tried: under English (United States) (Windows has no name for Rohingya and would show
// "Private use (qaa-Latn)"), then, only if Windows refuses that, under the keyboard's own language number
// (the route of 2.0.0, which always reached the list). It stops at the first one the check finds in the list.
//
// Runs: from Setup (as the installing account and as the signed-in person), and once at each sign-in through the
// Run key. After it has once put the keyboard in a person's list it does nothing more for that person, so a person
// who removes the keyboard later keeps it removed. --setup = always check (Setup); --remove = take it out.
// No network. Nothing typed is read. Log: %TEMP%\RLIRohingyaPhonetic-setup.log and
// %ProgramData%\RLI Rohingya Phonetic\setup.log.
#include <windows.h>
#include <shlobj.h>
#include <cstdarg>
#include <cstdio>
#include <cwchar>
#include <string>
#include <vector>

static const wchar_t KEY[] = L"Software\\Rohingya Language Institute\\RLI Rohingya Phonetic";
static const wchar_t UPROF[] = L"Control Panel\\International\\User Profile";
static const GUID CLSID_RLI = {0xB9D4760F, 0x4C07, 0x44E5, {0x86, 0xC5, 0x54, 0xB7, 0x83, 0xA9, 0x42, 0xD2}};
static const GUID PROFILE_RLI = {0x0BF6E755, 0x2B23, 0x405A, {0x9A, 0xD0, 0x88, 0x5B, 0x66, 0x36, 0xA4, 0xAB}};
static const wchar_t TIPGUIDS[] = L"{B9D4760F-4C07-44E5-86C5-54B783A942D2}{0BF6E755-2B23-405A-9AD0-885B6636A4AB}";

#define ILOT_UNINSTALL 0x00000001
typedef struct tagLAYOUTORTIPPROFILE {
  DWORD dwProfileType;
  LANGID langid;
  CLSID clsid;
  GUID guidProfile;
  GUID catid;
  DWORD dwSubstituteLayout;
  DWORD dwFlags;
  WCHAR szId[MAX_PATH];
} LAYOUTORTIPPROFILE;
#define LOTP_INPUTPROCESSOR 1
typedef BOOL(WINAPI *InstallFn)(LPCWSTR, DWORD);
typedef UINT(WINAPI *EnumFn)(LPCWSTR, LPCWSTR, LPCWSTR, LAYOUTORTIPPROFILE *, UINT);
static InstallFn g_install;  // from GetProcAddress: Microsoft ships no import library
static EnumFn g_enum;

static void log(const wchar_t *fmt, ...) {
  wchar_t msg[1024];
  va_list a; va_start(a, fmt); _vsnwprintf(msg, 1023, fmt, a); va_end(a); msg[1023] = 0;
  SYSTEMTIME t; GetLocalTime(&t);
  wchar_t user[256] = L"?"; DWORD un = 256; GetUserNameW(user, &un);
  wchar_t line[1400];
  _snwprintf(line, 1399, L"%04d-%02d-%02dT%02d:%02d:%02d  [helper %ls] %ls\r\n", t.wYear, t.wMonth, t.wDay, t.wHour, t.wMinute, t.wSecond, user, msg);
  line[1399] = 0;
  std::string u8; int n = WideCharToMultiByte(CP_UTF8, 0, line, -1, nullptr, 0, nullptr, nullptr);
  if (n > 1) { u8.resize(n - 1); WideCharToMultiByte(CP_UTF8, 0, line, -1, &u8[0], n, nullptr, nullptr); }
  wchar_t p[MAX_PATH];
  std::vector<std::wstring> files;
  DWORD l = GetEnvironmentVariableW(L"TEMP", p, MAX_PATH);
  if (l && l < MAX_PATH) files.push_back(std::wstring(p) + L"\\RLIRohingyaPhonetic-setup.log");
  if (SUCCEEDED(SHGetFolderPathW(nullptr, CSIDL_COMMON_APPDATA, nullptr, 0, p))) {
    std::wstring d = std::wstring(p) + L"\\RLI Rohingya Phonetic";
    CreateDirectoryW(d.c_str(), nullptr);
    files.push_back(d + L"\\setup.log");
  }
  for (auto &f : files) {
    HANDLE h = CreateFileW(f.c_str(), FILE_APPEND_DATA, FILE_SHARE_READ | FILE_SHARE_WRITE, nullptr, OPEN_ALWAYS, FILE_ATTRIBUTE_NORMAL, nullptr);
    if (h == INVALID_HANDLE_VALUE) continue;
    DWORD w; WriteFile(h, u8.data(), (DWORD)u8.size(), &w, nullptr); CloseHandle(h);
  }
}

static DWORD get_dword(HKEY root, const wchar_t *key, const wchar_t *name) {
  DWORD v = 0, sz = sizeof v;
  if (RegGetValueW(root, key, name, RRF_RT_REG_DWORD, nullptr, &v, &sz) != ERROR_SUCCESS) return 0;
  return v;
}
static void set_dword(const wchar_t *name, DWORD v) {
  HKEY k;
  if (RegCreateKeyExW(HKEY_CURRENT_USER, KEY, 0, nullptr, 0, KEY_SET_VALUE, nullptr, &k, nullptr) == ERROR_SUCCESS) {
    RegSetValueExW(k, name, 0, REG_DWORD, (const BYTE *)&v, sizeof v); RegCloseKey(k);
  }
}

// Every entry of our keyboard that is switched on in this person's list (language number + Windows' own id string).
static std::vector<LAYOUTORTIPPROFILE> ours_in_list() {
  std::vector<LAYOUTORTIPPROFILE> r;
  if (!g_enum) return r;
  UINT n = g_enum(nullptr, nullptr, nullptr, nullptr, 0);
  if (!n || n > 4096) return r;
  // Microsoft's page says only "the length of the buffer" (items or bytes?). The buffer holds n + 64 items and the
  // length is given in bytes: read either way it fits, because Windows copies only the items that are switched on.
  std::vector<LAYOUTORTIPPROFILE> all(n + 64);
  n = g_enum(nullptr, nullptr, nullptr, all.data(), (UINT)(all.size() * sizeof(LAYOUTORTIPPROFILE)));
  for (UINT i = 0; i < n && i < all.size(); i++) {
    const LAYOUTORTIPPROFILE &p = all[i];
    if (p.dwProfileType == LOTP_INPUTPROCESSOR && IsEqualGUID(p.clsid, CLSID_RLI) && IsEqualGUID(p.guidProfile, PROFILE_RLI)) r.push_back(p);
  }
  return r;
}
static void log_list(const wchar_t *when) {
  if (!g_enum) return;
  UINT n = g_enum(nullptr, nullptr, nullptr, nullptr, 0);
  std::vector<LAYOUTORTIPPROFILE> all(n + 64);
  if (n) n = g_enum(nullptr, nullptr, nullptr, all.data(), (UINT)(all.size() * sizeof(LAYOUTORTIPPROFILE)));
  std::wstring s;
  for (UINT i = 0; i < n && i < all.size(); i++) { if (!s.empty()) s += L", "; s += all[i].szId; }
  log(L"%ls: keyboards switched on (%u): %ls", when, n, s.c_str());
}

// The number Windows lent Rohingya for this person, if Rohingya is in their languages.
static LANGID rohingya_number() {
  const wchar_t *tags[] = {L"rhg-Rohg", L"rhg"};
  for (auto t : tags) {
    std::wstring k = std::wstring(UPROF) + L"\\" + t;
    DWORD v = get_dword(HKEY_CURRENT_USER, k.c_str(), L"TransientLangId");
    if (v) return (LANGID)v;
  }
  return 0;
}

static bool in_list_as(LANGID id) { for (auto &p : ours_in_list()) if (p.langid == id) return true; return false; }
static bool try_install(LANGID id) {
  // Microsoft's page shows both "0412:" and "0x0412:" forms, so both are tried; the check decides.
  wchar_t a[160], b[160];
  _snwprintf(a, 159, L"%04X:%ls", id, TIPGUIDS); a[159] = 0;
  _snwprintf(b, 159, L"0x%04X:%ls", id, TIPGUIDS); b[159] = 0;
  const wchar_t *forms[] = {a, b};
  for (auto f : forms) {
    BOOL ok = g_install ? g_install(f, 0) : FALSE;
    for (int i = 0; i < 6; i++) {          // Windows may take a moment to write the list
      if (in_list_as(id)) { log(L"added %ls: InstallLayoutOrTip=%d, check: IN THE LIST", f, ok); return true; }
      Sleep(250);
    }
    log(L"added %ls: InstallLayoutOrTip=%d, check: not in the list", f, ok);
  }
  return false;
}

int WINAPI wWinMain(HINSTANCE, HINSTANCE, PWSTR args, int) {
  bool setup = args && wcsstr(args, L"--setup");
  bool remove = args && wcsstr(args, L"--remove");
  wchar_t sys[MAX_PATH]; GetSystemDirectoryW(sys, MAX_PATH);
  HMODULE dll = LoadLibraryW((std::wstring(sys) + L"\\input.dll").c_str());   // full path: never a planted copy
  if (dll) {
    g_install = (InstallFn)GetProcAddress(dll, "InstallLayoutOrTip");
    g_enum = (EnumFn)GetProcAddress(dll, "EnumEnabledLayoutOrTip");
  }
  log(L"---- %ls (input.dll %ls)", remove ? L"remove" : setup ? L"setup" : L"sign-in", (g_install && g_enum) ? L"OK" : L"MISSING");
  if (!g_install || !g_enum) return 2;

  if (remove) {
    for (auto &p : ours_in_list()) { BOOL ok = g_install(p.szId, ILOT_UNINSTALL); log(L"removed %ls: %d", p.szId, ok); }
    HKEY k; if (RegOpenKeyExW(HKEY_CURRENT_USER, KEY, 0, KEY_SET_VALUE, &k) == ERROR_SUCCESS) { RegDeleteValueW(k, L"KeyboardOnEnglish"); RegCloseKey(k); }
    log_list(L"after");
    return 0;
  }

  if (!setup && get_dword(HKEY_CURRENT_USER, KEY, L"KeyboardOnEnglish") == 1) { log(L"already set up for this person"); return 0; }
  log_list(L"before");
  LANGID rhg = rohingya_number();
  // The keyboard sits under English (United States). Windows has no name for Rohingya and
  // showed "Private use (qaa-Latn)", so an entry under any other number is moved to English once.
  auto odd = [&](LANGID id) { return id != 0x0409; };
  auto have = ours_in_list();
  bool good = false;
  for (auto &p : have) if (!odd(p.langid)) good = true;
  if (good) {
    for (auto &p : have) if (odd(p.langid)) { BOOL r = g_install(p.szId, ILOT_UNINSTALL); log(L"removed other entry %ls: %d", p.szId, r); }
    log(L"in the list under English (United States)");
  } else {
    std::vector<std::wstring> oddIds;
    for (auto &p : have) oddIds.push_back(p.szId);
    auto proper = [&]() { for (auto &p : ours_in_list()) if (!odd(p.langid)) return true; return false; };
    bool ok = try_install(0x0409) && proper();                  // 1. under English (United States)
    if (ok) {
      for (auto &id : oddIds) { BOOL r = g_install(id.c_str(), ILOT_UNINSTALL); log(L"removed other entry %ls: %d", id.c_str(), r); }
      if (!proper()) ok = try_install(0x0409);                  // never leave the list without it
    } else if (!have.empty()) {
      ok = true;                                                // keep the working entry rather than none
      log(L"kept %ls (English (United States) was not accepted)", have[0].szId);
    } else {                                                    // 2. its own language number (route of 2.0.0)
      DWORD c = get_dword(HKEY_LOCAL_MACHINE, KEY, L"LangId");
      if (rhg) ok = try_install(rhg);
      if (!ok && c && c != 0x0409 && c != rhg) ok = try_install((LANGID)c);
      if (!ok && rhg != 0x2000 && c != 0x2000) ok = try_install(0x2000);
    }
    log_list(L"after");
    if (ours_in_list().empty()) ok = false;
    if (!ok) { log(L"NOT in the list; will try again at the next sign-in"); return 1; }
  }
  set_dword(L"KeyboardOnEnglish", 1);
  return 0;
}
