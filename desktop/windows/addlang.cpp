// Rohingya Phonetic Keyboard: puts the keyboard in the signed-in person's Windows keyboard list (Windows key + Space)
// and checks that it is really there. Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute.
//
// Why this program exists (20 Dec 2026): on real PCs, Setup 2.0.1 to 2.0.3 finished but the keyboard was not in
// the list. Those versions relied on PowerShell (Set-WinUserLanguageList) alone. This program uses Windows' own
// functions from input.dll instead, the same ones other keyboard makers use:
//   InstallLayoutOrTip       adds a keyboard to the current person's list
//   EnumEnabledLayoutOrTip   lists the keyboards that are switched on, so the result can be checked
// Where: under the Rohingya language. Windows knows the language Rohingya (rhg) by name, but today's Windows drops
// every tag that carries the Rohingya script code (rhg-Rohg), measured on fresh Windows on 30 Dec 2026. So the
// language is added to the person's list through Windows' own list command, first as rhg-Rohg (kept by a Windows that
// has learnt the script code) and otherwise as rhg-Zzzz, which Windows keeps and names "Rohingya". Windows lends that
// entry a language number; the keyboard is added under the number read back, never under an assumed one. A keyboard
// that an earlier version left on Windows' placeholder entry ("Private use (qaa-Latn)") is moved there, and leaves
// the earlier entry only once it stands under Rohingya. Only when the
// language cannot be added (the list command is blocked, for example) the earlier route is used: the number Setup
// chose, then 0x2000, and last under English (United States), so the person is never left without the keyboard.
// A failed try is remembered for that build of Windows, so the move is not tried again at every sign-in.
// Runs: from Setup (as the installing account and as the signed-in person), and once at each sign-in through the
// Run key. Once the keyboard stands under Rohingya for a person, a sign-in run only checks that it is still there
// and adds it again if Windows dropped it. --setup = always check (Setup); --remove = take it out;
// --claim-font / --remove-font = Setup's and the uninstaller's steps for the font in Windows' Fonts folder.
// --keep-files "<folder>" = take the folder's installed files off Windows' "delete at restart" list (see pending.h).
// No network. Nothing typed is read. Log: %TEMP%\RLIRohingyaPhonetic-setup.log and
// %ProgramData%\RLI Rohingya Phonetic\setup.log.
#include <windows.h>
#include <shlobj.h>
#include <sddl.h>
#include <bcrypt.h>
#include <cstdarg>
#include <cstdio>
#include <cwchar>
#include <string>
#include <vector>
#include "pending.h"

// Deletes a file; a read-only mark (a copy takes it over from its source) does not stand in the way.
static bool delete_file(const wchar_t *path) {
  SetFileAttributesW(path, FILE_ATTRIBUTE_NORMAL);
  return DeleteFileW(path);
}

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
#define LOTP_KEYBOARDLAYOUT 2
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
// Setup's entry that runs this helper at each sign-in. Only a plain "not there" counts as gone.
static bool starts_at_sign_in() {
  return RegGetValueW(HKEY_LOCAL_MACHINE, L"Software\\Microsoft\\Windows\\CurrentVersion\\Run", L"RLI Rohingya Phonetic",
                      RRF_RT_ANY, nullptr, nullptr, nullptr) != ERROR_FILE_NOT_FOUND;
}
static void set_dword(const wchar_t *name, DWORD v) {
  HKEY k;
  if (RegCreateKeyExW(HKEY_CURRENT_USER, KEY, 0, nullptr, 0, KEY_SET_VALUE, nullptr, &k, nullptr) == ERROR_SUCCESS) {
    RegSetValueExW(k, name, 0, REG_DWORD, (const BYTE *)&v, sizeof v); RegCloseKey(k);
  }
}

// ---- Ctrl+Shift belongs to the line direction ----
// Since 2.0.4 the keyboard sits under English (United States), next to the US keyboard. Windows' "switch keyboard
// layout" shortcut (Ctrl+Shift by default) then flips between the two English keyboards, so Ctrl+Right Shift, the
// shortcut that starts a line from the right in Word, Notepad and text boxes, also switched the keyboard back to US
// (real PC, 22 Dec 2026: Word received English letters). For a language of its own with one keyboard, the
// shortcut has nothing to flip. So this person's "switch keyboard layout" shortcut is set to none;
// Windows key + Space still switches. The earlier setting is kept and restored when the keyboard is removed.
static const wchar_t TOGGLE[] = L"Keyboard Layout\\Toggle";
static std::wstring get_sz(HKEY root, const wchar_t *key, const wchar_t *name, bool *found) {
  wchar_t b[16] = {}; DWORD sz = sizeof b;
  *found = RegGetValueW(root, key, name, RRF_RT_REG_SZ, nullptr, b, &sz) == ERROR_SUCCESS;
  return *found ? std::wstring(b) : std::wstring();
}
static void set_sz(HKEY root, const wchar_t *key, const wchar_t *name, const std::wstring &v) {
  HKEY k;
  if (RegCreateKeyExW(root, key, 0, nullptr, 0, KEY_SET_VALUE, nullptr, &k, nullptr) == ERROR_SUCCESS) {
    RegSetValueExW(k, name, 0, REG_SZ, (const BYTE *)v.c_str(), (DWORD)((v.size() + 1) * sizeof(wchar_t)));
    RegCloseKey(k);
  }
}
static void free_ctrl_shift() {
  bool found;
  std::wstring layout = get_sz(HKEY_CURRENT_USER, TOGGLE, L"Layout Hotkey", &found);
  if (found && layout != L"2") return;                           // already not Ctrl+Shift (missing = Windows' default, Ctrl+Shift)
  bool saved; get_sz(HKEY_CURRENT_USER, KEY, L"LayoutHotkeyBefore", &saved);
  if (!saved) set_sz(HKEY_CURRENT_USER, KEY, L"LayoutHotkeyBefore", found ? layout : L"");
  set_sz(HKEY_CURRENT_USER, TOGGLE, L"Layout Hotkey", L"3");    // 3 = not assigned
  SystemParametersInfoW(SPI_SETLANGTOGGLE, 0, nullptr, 0);       // Windows reads the shortcut again now
  log(L"switch-keyboard-layout shortcut: Ctrl+Shift -> none (Ctrl+Right Shift = line direction)");
}
static void restore_ctrl_shift() {
  bool saved; std::wstring before = get_sz(HKEY_CURRENT_USER, KEY, L"LayoutHotkeyBefore", &saved);
  if (!saved) return;
  bool found; std::wstring now = get_sz(HKEY_CURRENT_USER, TOGGLE, L"Layout Hotkey", &found);
  if (found && now == L"3") {                                     // not changed by the person since: put it back
    if (before.empty()) { HKEY k; if (RegOpenKeyExW(HKEY_CURRENT_USER, TOGGLE, 0, KEY_SET_VALUE, &k) == ERROR_SUCCESS) { RegDeleteValueW(k, L"Layout Hotkey"); RegCloseKey(k); } }
    else set_sz(HKEY_CURRENT_USER, TOGGLE, L"Layout Hotkey", before);
    SystemParametersInfoW(SPI_SETLANGTOGGLE, 0, nullptr, 0);
    log(L"switch-keyboard-layout shortcut restored");
  }
  HKEY k; if (RegOpenKeyExW(HKEY_CURRENT_USER, KEY, 0, KEY_SET_VALUE, &k) == ERROR_SUCCESS) { RegDeleteValueW(k, L"LayoutHotkeyBefore"); RegCloseKey(k); }
}

// The person's own keyboard list as Windows keeps it (Settings > Time & language reads it): one key per language with
// one value per keyboard, named like the id string ("2000:{CLSID}{profile}"). EnumEnabledLayoutOrTip can also report a
// keyboard that is only switched on by default where it was registered, while the person's list does not hold it
// (seen on a real PC: Setup then believed the keyboard was there and it was not). Where this list cannot be read
// (older Windows), the answer of EnumEnabledLayoutOrTip is used alone.
static const wchar_t USER_PROFILE[] = L"Control Panel\\International\\User Profile";
static bool in_person_list(const wchar_t *id) {
  HKEY root;
  if (RegOpenKeyExW(HKEY_CURRENT_USER, USER_PROFILE, 0, KEY_READ, &root) != ERROR_SUCCESS) return true;
  bool found = false, any = false;
  wchar_t name[128];
  for (DWORD i = 0; !found; i++) {
    DWORD len = 128;
    if (RegEnumKeyExW(root, i, name, &len, nullptr, nullptr, nullptr, nullptr) != ERROR_SUCCESS) break;
    any = true;
    HKEY lang;
    if (RegOpenKeyExW(root, name, 0, KEY_READ, &lang) == ERROR_SUCCESS) {
      found = RegQueryValueExW(lang, id, nullptr, nullptr, nullptr, nullptr) == ERROR_SUCCESS;
      RegCloseKey(lang);
    }
  }
  RegCloseKey(root);
  return found || !any;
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
    if (p.dwProfileType == LOTP_INPUTPROCESSOR && IsEqualGUID(p.clsid, CLSID_RLI) && IsEqualGUID(p.guidProfile, PROFILE_RLI) &&
        in_person_list(p.szId))
      r.push_back(p);
  }
  return r;
}
// Windows puts a plain US keyboard beside a keyboard on a language number it lends (it shows as a second keyboard in
// the same entry). Win+Space then also stops on it and types English letters while the Rohingya entry is shown, which
// looks like the keyboard switching by itself. Only that one layout (US, 00000409) is taken off, and only on the
// given numbers: a layout the person or another product put on the Rohingya language stays.
static void take_off_plain_layouts(const std::vector<LANGID> &own_ids) {
  if (!g_enum || own_ids.empty()) return;
  UINT n = g_enum(nullptr, nullptr, nullptr, nullptr, 0);
  if (!n || n > 4096) return;
  std::vector<LAYOUTORTIPPROFILE> all(n + 64);
  n = g_enum(nullptr, nullptr, nullptr, all.data(), (UINT)(all.size() * sizeof(LAYOUTORTIPPROFILE)));
  for (UINT i = 0; i < n && i < all.size(); i++) {
    const LAYOUTORTIPPROFILE &p = all[i];
    if (p.dwProfileType != LOTP_KEYBOARDLAYOUT) continue;
    const wchar_t *layout = wcschr(p.szId, L':');
    if (!layout || _wcsicmp(layout + 1, L"00000409") != 0) continue;
    for (LANGID id : own_ids)
      if (p.langid == id) { BOOL r = g_install(p.szId, ILOT_UNINSTALL); log(L"plain keyboard taken off our entry: %ls: %d", p.szId, r); }
  }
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

// The Rohingya language in this person's list: its tag and the number Windows lent it. Windows keeps one key per
// language of the list; a language it has no fixed number for carries the lent one as TransientLangId.
static LANGID rohingya_number(std::wstring *tag = nullptr) {
  HKEY root;
  if (RegOpenKeyExW(HKEY_CURRENT_USER, UPROF, 0, KEY_READ, &root) != ERROR_SUCCESS) return 0;
  LANGID number = 0;
  wchar_t name[128];
  std::vector<wchar_t> listed(4096, 0);          // the list itself: a key left behind by a removed language does not count
  DWORD bytes = (DWORD)((listed.size() - 2) * sizeof(wchar_t));
  const bool have_list = RegGetValueW(root, nullptr, L"Languages", RRF_RT_REG_MULTI_SZ, nullptr, listed.data(), &bytes) == ERROR_SUCCESS;
  auto in_languages = [&](const wchar_t *tag) {
    if (!have_list) return true;
    for (const wchar_t *p = listed.data(); *p; p += wcslen(p) + 1) if (_wcsicmp(p, tag) == 0) return true;
    return false;
  };
  for (DWORD i = 0; !number; i++) {
    DWORD len = 128;
    if (RegEnumKeyExW(root, i, name, &len, nullptr, nullptr, nullptr, nullptr) != ERROR_SUCCESS) break;
    if (_wcsnicmp(name, L"rhg", 3) != 0 || (name[3] && name[3] != L'-') || !in_languages(name)) continue;
    number = (LANGID)get_dword(root, name, L"TransientLangId");
    if (number && tag) *tag = name;
  }
  RegCloseKey(root);
  return number;
}
static bool lent_number(LANGID id) { return id == 0x2000 || id == 0x2400 || id == 0x2800 || id == 0x2C00; }

// Windows' own list command, run hidden and waited for. The list the person has is read and written back with the
// one change, so every other language keeps its keyboards. A run that does not finish is ended: left alone it could
// write an old copy of the list later, over what this program did in between.
enum ListResult { LIST_DONE, LIST_FAILED, LIST_TIMED_OUT };
static ListResult run_list_command(const wchar_t *tag, bool add) {
  wchar_t sys[MAX_PATH];
  if (!GetSystemDirectoryW(sys, MAX_PATH)) return LIST_FAILED;
  std::wstring exe = std::wstring(sys) + L"\\WindowsPowerShell\\v1.0\\powershell.exe";
  std::wstring script = L"$l = Get-WinUserLanguageList; ";
  // Added second, right after the person's first language, not at the end: with another right-to-left language
  // already second, a Rohingya entry added third was left out of Windows+Space and Alt+Shift altogether (measured
  // 2 Jan 2027, Windows Server 2025), while the other language added after Rohingya left all three reachable.
  if (add) script += std::wstring(L"if (-not ($l | Where-Object { $_.LanguageTag -like 'rhg*' })) { $l.Insert([Math]::Min(1, $l.Count), '") + tag + L"'); Set-WinUserLanguageList $l -Force -WarningAction SilentlyContinue }";
  else script += std::wstring(L"$e = $l | Where-Object { $_.LanguageTag -eq '") + tag + L"' } | Select-Object -First 1; if ($e) { [void]$l.Remove($e); Set-WinUserLanguageList $l -Force -WarningAction SilentlyContinue }";
  std::wstring cmd = L"\"" + exe + L"\" -NoProfile -NonInteractive -ExecutionPolicy Bypass -Command \"" + script + L"\"";
  STARTUPINFOW si = {}; si.cb = sizeof si; si.dwFlags = STARTF_USESHOWWINDOW; si.wShowWindow = SW_HIDE;
  PROCESS_INFORMATION pi = {};
  std::vector<wchar_t> line(cmd.begin(), cmd.end()); line.push_back(0);
  if (!CreateProcessW(exe.c_str(), line.data(), nullptr, nullptr, FALSE, CREATE_NO_WINDOW, nullptr, nullptr, &si, &pi)) {
    log(L"language %ls: the list command could not start (error %lu)", tag, GetLastError());
    return LIST_FAILED;
  }
  ListResult result = LIST_DONE;
  if (WaitForSingleObject(pi.hProcess, 120000) != WAIT_OBJECT_0) {
    TerminateProcess(pi.hProcess, 1);
    WaitForSingleObject(pi.hProcess, 10000);
    log(L"language %ls: the list command did not finish in time and was ended", tag);
    result = LIST_TIMED_OUT;
  } else {
    DWORD code = 1;
    GetExitCodeProcess(pi.hProcess, &code);
    if (code != 0) result = LIST_FAILED;
  }
  CloseHandle(pi.hThread); CloseHandle(pi.hProcess);
  return result;
}
// The name of the language. Windows knows the language of the tag it kept but shows the tag itself in the list
// that Windows+Space opens. Setup (administrator) gives the tag a definition named Rohingya, right to left, with
// Windows' own builder for such definitions (add-language.ps1 -Name). Measured 1 Jan 2027 on Windows Server 2025:
// the list then reads "Rohingya", at once when it had not shown the entry before, otherwise from the next sign-in;
// typing is unchanged. The definition is for the whole computer and must come after the language is in the list:
// a language added while its tag has a definition gets no number from Windows (measured the same day). So Setup
// takes the definition out before it adds the language (-Unname) and puts it in once the keyboard stands under it.
static bool rohingya_tag(const std::wstring &t) {
  if (t.size() != 8 || _wcsnicmp(t.c_str(), L"rhg-", 4) != 0) return false;
  for (size_t i = 4; i < 8; i++) if (!((t[i] >= L'a' && t[i] <= L'z') || (t[i] >= L'A' && t[i] <= L'Z'))) return false;
  return true;
}
static void run_name_script(const std::wstring &arguments, const wchar_t *what) {
  wchar_t sys[MAX_PATH], me[MAX_PATH];
  if (!GetSystemDirectoryW(sys, MAX_PATH)) return;
  DWORD n = GetModuleFileNameW(nullptr, me, MAX_PATH);
  if (!n || n >= MAX_PATH) return;
  std::wstring dir(me); dir.erase(dir.find_last_of(L'\\'));
  std::wstring exe = std::wstring(sys) + L"\\WindowsPowerShell\\v1.0\\powershell.exe";
  std::wstring cmd = L"\"" + exe + L"\" -NoProfile -NonInteractive -ExecutionPolicy Bypass -File \"" + dir + L"\\add-language.ps1\" -Dir \"" + dir + L"\" " + arguments;
  STARTUPINFOW si = {}; si.cb = sizeof si; si.dwFlags = STARTF_USESHOWWINDOW; si.wShowWindow = SW_HIDE;
  PROCESS_INFORMATION pi = {};
  std::vector<wchar_t> line(cmd.begin(), cmd.end()); line.push_back(0);
  if (!CreateProcessW(exe.c_str(), line.data(), nullptr, nullptr, FALSE, CREATE_NO_WINDOW, nullptr, nullptr, &si, &pi)) {
    log(L"language name (%ls): the command could not start (error %lu)", what, GetLastError());
    return;
  }
  if (WaitForSingleObject(pi.hProcess, 120000) != WAIT_OBJECT_0) {
    TerminateProcess(pi.hProcess, 1);
    WaitForSingleObject(pi.hProcess, 10000);
    log(L"language name (%ls): the command did not finish in time and was ended", what);
  } else {
    DWORD code = 1;
    GetExitCodeProcess(pi.hProcess, &code);
    if (code != 0) log(L"language name (%ls): the command ended with %lu", what, code);
  }
  CloseHandle(pi.hThread); CloseHandle(pi.hProcess);
}
static void name_language(const std::wstring &tag) { if (rohingya_tag(tag)) run_name_script(L"-Name " + tag, L"name"); }
static void unname_language() { run_name_script(L"-Unname", L"take out"); }
// Rohingya tags that stand in the person's list without a number from Windows: no keyboard can stand under them.
static std::vector<std::wstring> rohingya_without_number() {
  std::vector<std::wstring> found;
  HKEY root;
  if (RegOpenKeyExW(HKEY_CURRENT_USER, UPROF, 0, KEY_READ, &root) != ERROR_SUCCESS) return found;
  std::vector<wchar_t> listed(4096, 0);
  DWORD bytes = (DWORD)((listed.size() - 2) * sizeof(wchar_t));
  if (RegGetValueW(root, nullptr, L"Languages", RRF_RT_REG_MULTI_SZ, nullptr, listed.data(), &bytes) == ERROR_SUCCESS)
    for (const wchar_t *p = listed.data(); *p; p += wcslen(p) + 1)
      if (_wcsnicmp(p, L"rhg", 3) == 0 && (!p[3] || p[3] == L'-') && !get_dword(root, p, L"TransientLangId")) found.push_back(p);
  RegCloseKey(root);
  return found;
}
// The Rohingya language in the person's list. Returns the number Windows lent it, or 0 when Windows kept neither
// tag. *added names the tag this run added (empty when the language was there already).
// *refused stays true only when the list command ran and Windows did not keep the language.
static LANGID add_rohingya_language(std::wstring *added, bool *refused) {
  *refused = true;
  std::wstring tag;
  LANGID number = rohingya_number(&tag);
  if (number) { log(L"language: %ls is in the list, number 0x%04X", tag.c_str(), number); return number; }
  for (auto &dead : rohingya_without_number()) {                // left by an earlier run: it would stop the adding below
    ListResult out = run_list_command(dead.c_str(), false);
    log(L"language %ls: stood in the list without a number, taken out: %ls", dead.c_str(), out == LIST_DONE ? L"done" : L"failed");
  }
  // rhg-Rohg is the true tag; Windows does not keep it yet. rhg-Zzzz is the one Setup names "Rohingya". rhg-Qaaa is
  // for a person of this computer who adds the language after that name was defined: Windows gives the named tag no
  // number then, and this one it does (its name in the list stays the tag).
  const wchar_t *tags[] = {L"rhg-Rohg", L"rhg-Zzzz", L"rhg-Qaaa"};
  bool numberless = false;
  for (auto t : tags) {
    ListResult ran = run_list_command(t, true);
    for (int i = 0; i < 8 && !number; i++) {   // Windows may take a moment to write the list
      number = rohingya_number(&tag);
      if (!number) Sleep(250);
    }
    log(L"language %ls: list command %ls, %ls", t, ran == LIST_DONE ? L"ran" : L"failed", number ? L"KEPT by Windows" : L"not kept by Windows");
    if (number) { *added = tag; log(L"language: %ls, number 0x%04X", tag.c_str(), number); return number; }
    if (ran != LIST_DONE) { *refused = false; break; }   // the command itself failed: Windows refused nothing
    // Kept in the list but without a number: an entry no keyboard can stand under. It is taken out again and the
    // next tag is tried. Windows refused nothing in that case, so the next sign-in may try again.
    for (auto &dead : rohingya_without_number()) {
      ListResult out = run_list_command(dead.c_str(), false);
      log(L"language %ls: kept without a number, taken out again: %ls", dead.c_str(), out == LIST_DONE ? L"done" : L"failed");
      numberless = true;
    }
  }
  if (numberless) *refused = false;
  return 0;
}
// The build of Windows, for remembering that this Windows did not keep the language.
static DWORD windows_build() {
  bool found;
  std::wstring b = get_sz(HKEY_LOCAL_MACHINE, L"SOFTWARE\\Microsoft\\Windows NT\\CurrentVersion", L"CurrentBuildNumber", &found);
  return found ? (DWORD)_wtoi(b.c_str()) : 0;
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

// Windows' list is read and written as raw data, because its empty entries ("delete") must be kept exactly.
// ours: true for a "delete at restart" entry that must go off the list.
template <class Ours> static int take_off_restart_list(Ours ours, int *taken = nullptr) {
  static const wchar_t SM[] = L"SYSTEM\\CurrentControlSet\\Control\\Session Manager";
  static const wchar_t VAL[] = L"PendingFileRenameOperations";
  HKEY k;
  if (RegOpenKeyExW(HKEY_LOCAL_MACHINE, SM, 0, KEY_QUERY_VALUE | KEY_SET_VALUE, &k) != ERROR_SUCCESS) { log(L"keep files: no access"); return 2; }
  DWORD type = 0, bytes = 0;
  LONG r = RegQueryValueExW(k, VAL, nullptr, &type, nullptr, &bytes);
  if (r != ERROR_SUCCESS || type != REG_MULTI_SZ || bytes < sizeof(wchar_t)) { RegCloseKey(k); return 0; }
  std::vector<wchar_t> data(bytes / sizeof(wchar_t) + 1, 0);
  DWORD got = bytes;
  if (RegQueryValueExW(k, VAL, nullptr, &type, (BYTE *)data.data(), &got) != ERROR_SUCCESS) { RegCloseKey(k); return 2; }
  const std::vector<std::wstring> items = pending::split(data.data(), got / sizeof(wchar_t));
  std::vector<std::wstring> kept;
  int removed = 0;
  const size_t pairs = items.size() - items.size() % 2;
  for (size_t i = 0; i < pairs; i += 2) {
    if (items[i + 1].empty() && ours(items[i])) { removed++; log(L"keep files: no longer deleted at restart: %ls", items[i].c_str()); continue; }
    kept.push_back(items[i]); kept.push_back(items[i + 1]);
  }
  for (size_t i = pairs; i < items.size(); i++) kept.push_back(items[i]);   // an odd leftover is kept as it was
  if (taken) *taken = removed;
  if (removed) {
    if (kept.empty()) r = RegDeleteValueW(k, VAL);
    else { std::vector<wchar_t> out = pending::join(kept); r = RegSetValueExW(k, VAL, 0, REG_MULTI_SZ, (const BYTE *)out.data(), (DWORD)(out.size() * sizeof(wchar_t))); }
    log(L"keep files: %d taken off, write=%ld", removed, r);
  }
  RegCloseKey(k);
  return 0;
}
// Setup runs this as administrator right after copying the files: the folder's installed files come off the list.
static int keep_files(const wchar_t *args) {
  const wchar_t *q = wcschr(args, L'"');
  const wchar_t *e = q ? wcschr(q + 1, L'"') : nullptr;
  if (!q || !e) { log(L"keep files: no folder given"); return 2; }
  const std::wstring folder(q + 1, e - q - 1);
  return take_off_restart_list([&](const std::wstring &source) { return pending::removes_installed(source, folder); });
}
// The same for single files, by their exact names. Returns how many entries came off.
static int restart_list_without(const std::vector<std::wstring> &files) {
  int taken = 0;
  take_off_restart_list([&](const std::wstring &source) {
    for (auto &f : files) if (pending::plain_path(source) == pending::plain_path(f)) return true;
    return false;
  }, &taken);
  return taken;
}

// The font. Setup puts RLI Sans in Windows' Fonts folder for every user and keeps the same file next to this program.
// Without it Word still shows the name "RLI Sans" but draws Rohingya with Windows' fallback font: the letters stand
// apart and tone marks slide off their letters (reproduced on a real PC, 23 Dec 2026). So at every run the Fonts
// folder copy is compared with ours; when it is missing or different, ours is loaded for this sign-in session
// (AddFontResource, no administrator rights needed) and programs are told, so an open Word picks it up at once. Run
// by Setup (administrator), the copy in the Fonts folder is also put right.
static bool read_file(const std::wstring &path, std::vector<char> &out) {
  HANDLE f = CreateFileW(path.c_str(), GENERIC_READ, FILE_SHARE_READ | FILE_SHARE_WRITE | FILE_SHARE_DELETE, nullptr, OPEN_EXISTING, 0, nullptr);
  if (f == INVALID_HANDLE_VALUE) return false;
  LARGE_INTEGER size = {};
  bool ok = GetFileSizeEx(f, &size) && size.QuadPart > 0 && size.QuadPart < (64 << 20);
  if (ok) {
    out.resize((size_t)size.QuadPart);
    DWORD got = 0;
    ok = ReadFile(f, out.data(), (DWORD)out.size(), &got, nullptr) && got == out.size();
  }
  CloseHandle(f);
  return ok;
}
// ---- Whose font is the copy in Windows' Fonts folder? ----
// The keyboard needs its own version of RLI Sans while it is installed, and removal must leave the computer as it
// found it. So Setup writes down, under the Institute's key:
//   FontOwner  1  the keyboard's own: Setup put it there; removal takes it out
//              2  the person's, and the same version as the keyboard's: left alone, stays on removal
//              3  the person's, another version: kept byte for byte beside the keyboard's own copy (fonts\kept-...)
//                 and put back on removal
//   FontHash   the SHA-256 of the file Setup itself put in the Fonts folder (FontHashNext: of the file it is
//              about to put there, written before the file, so that a run cut short in between is understood)
// What is written down about a font that is the person's is never changed by a repair or an update. And whatever is
// written down, a file in the Fonts folder is replaced or removed only while it still is, byte for byte, the file
// Setup put there: a font the person installs later under the same name is theirs and stays.
static const wchar_t FONT_FILE[] = L"RLISans-Regular.ttf", FONT_NAME[] = L"RLI Sans (TrueType)";
static const wchar_t FONT_OWNER[] = L"FontOwner", FONT_HASH[] = L"FontHash", FONT_HASH_NEXT[] = L"FontHashNext";
static const wchar_t FONT_NAME_BEFORE[] = L"FontNameBefore", FONT_NAME_KEPT[] = L"FontNameKept";
static const wchar_t FONT_LIST[] = L"Software\\Microsoft\\Windows NT\\CurrentVersion\\Fonts";
enum { FONT_UNDECIDED = 0, FONT_OURS = 1, FONT_THEIRS_SAME = 2, FONT_THEIRS_KEPT = 3 };
enum { NAME_UNSEEN = 0, NAME_WAS_OTHER = 1, NAME_WAS_ABSENT = 2, NAME_WAS_THIS = 3 };
// Every version of RLI Sans a release of this keyboard has installed (1.000, 1.001, 1.002). Releases before
// ownership was written down left only a mark; the mark counts only for one of these files.
static const wchar_t *const FONT_RELEASED[] = {
  L"08c3a592bea029f32ec97332d9a74c995378d2bf01a6f82eda896134d9ed1bb4",
  L"8ad4c684b3198660b4afaaa0561a0cb6591c79e3f2c4508827c7fb9b3ce6b518",
  L"7b2d2efcd52b64d98e0eb339c03dacb2039b6d0754f504d0d08ec670f29b21bb",
};
static bool exists(const std::wstring &path) { return GetFileAttributesW(path.c_str()) != INVALID_FILE_ATTRIBUTES; }
// SHA-256 of a file as 64 hexadecimal digits; empty when the file is not there or cannot be read.
static std::wstring file_hash(const std::wstring &path) {
  std::vector<char> data;
  if (!read_file(path, data)) return L"";
  BYTE digest[32];
  BCRYPT_ALG_HANDLE sha = nullptr;
  if (BCryptOpenAlgorithmProvider(&sha, BCRYPT_SHA256_ALGORITHM, nullptr, 0) != 0) return L"";
  const bool ok = BCryptHash(sha, nullptr, 0, (PUCHAR)data.data(), (ULONG)data.size(), digest, sizeof digest) == 0;
  BCryptCloseAlgorithmProvider(sha, 0);
  if (!ok) return L"";
  wchar_t hex[65];
  for (int i = 0; i < 32; i++) swprintf(hex + 2 * i, 3, L"%02x", digest[i]);
  return hex;
}
static std::wstring machine_sz(const wchar_t *key, const wchar_t *name, bool *found = nullptr) {
  wchar_t b[1024] = {}; DWORD sz = sizeof b - sizeof(wchar_t);
  const bool ok = RegGetValueW(HKEY_LOCAL_MACHINE, key, name, RRF_RT_REG_SZ, nullptr, b, &sz) == ERROR_SUCCESS;
  if (found) *found = ok;
  return ok ? std::wstring(b) : std::wstring();
}
static void set_machine_dword(const wchar_t *name, DWORD v) {
  HKEY k;
  if (RegCreateKeyExW(HKEY_LOCAL_MACHINE, KEY, 0, nullptr, 0, KEY_SET_VALUE, nullptr, &k, nullptr) == ERROR_SUCCESS) {
    RegSetValueExW(k, name, 0, REG_DWORD, (const BYTE *)&v, sizeof v); RegCloseKey(k);
  }
}
static void delete_machine_value(const wchar_t *key, const wchar_t *name) {
  HKEY k;
  if (RegOpenKeyExW(HKEY_LOCAL_MACHINE, key, 0, KEY_SET_VALUE, &k) == ERROR_SUCCESS) { RegDeleteValueW(k, name); RegCloseKey(k); }
}
// hash: the file Setup put in the Fonts folder; empty when the file there is not Setup's.
static void set_font_owner(DWORD owner, const std::wstring &hash) {
  // The hash first: a run cut short between the two must not leave an owner with an older file's hash.
  if (hash.empty()) delete_machine_value(KEY, FONT_HASH);
  else set_sz(HKEY_LOCAL_MACHINE, KEY, FONT_HASH, hash);
  set_machine_dword(FONT_OWNER, owner);
  if (owner == FONT_OURS) set_machine_dword(FONT_FILE, 1);      // the mark earlier versions wrote; kept in step
  else delete_machine_value(KEY, FONT_FILE);
}
// The file Setup put in the Fonts folder, as noted. there: the file under the name now. A run that was cut short
// after placing a new file and before noting it is completed here.
static std::wstring noted_font(const std::wstring &there) {
  const std::wstring put = machine_sz(KEY, FONT_HASH), next = machine_sz(KEY, FONT_HASH_NEXT);
  if (!next.empty() && !there.empty() && there != next) delete_machine_value(KEY, FONT_HASH_NEXT);   // not that file
  if (next.empty() || there.empty() || there != next) return put;
  set_sz(HKEY_LOCAL_MACHINE, KEY, FONT_HASH, next);
  delete_machine_value(KEY, FONT_HASH_NEXT);
  return next;
}
static bool place_font(const std::wstring &source, const std::wstring &source_hash, const std::wstring &target);
// Brings the keyboard's own file under the name up to date; the note of the new file is written before the file.
static bool update_own_font(const std::wstring &ours, const std::wstring &own, const std::wstring &installed) {
  set_sz(HKEY_LOCAL_MACHINE, KEY, FONT_HASH_NEXT, own);
  const bool placed = place_font(ours, own, installed);
  if (placed) set_sz(HKEY_LOCAL_MACHINE, KEY, FONT_HASH, own);
  delete_machine_value(KEY, FONT_HASH_NEXT);
  return placed;
}
static void forget_font_notes() {
  for (const wchar_t *name : {FONT_OWNER, FONT_HASH, FONT_HASH_NEXT, FONT_FILE, FONT_NAME_KEPT, FONT_NAME_BEFORE, L"FontBySetup"}) delete_machine_value(KEY, name);
}
static bool font_paths(std::wstring &own, std::wstring &installed, std::wstring &kept) {
  wchar_t me[MAX_PATH]; DWORD n = GetModuleFileNameW(nullptr, me, MAX_PATH);
  wchar_t win[MAX_PATH];
  if (!n || n >= MAX_PATH || !GetWindowsDirectoryW(win, MAX_PATH)) return false;
  const std::wstring folder = std::wstring(me).substr(0, std::wstring(me).find_last_of(L'\\') + 1) + L"fonts\\";
  own = folder + FONT_FILE; kept = folder + L"kept-" + FONT_FILE;
  installed = std::wstring(win) + L"\\Fonts\\" + FONT_FILE;
  return true;
}
// Frees a file name in the Fonts folder: the file is deleted, or, while a program holds it, renamed aside (allowed
// for a file in use) with only the renamed copy marked for removal at the next restart. The name itself is never
// marked, so a file put under it before the restart is not removed. False when the name could not be freed.
static bool free_font_name(const std::wstring &path, std::wstring *aside = nullptr) {
  RemoveFontResourceW(path.c_str());
  if (!aside && delete_file(path.c_str())) return true;
  if (!exists(path)) return true;
  for (int n = 1; n <= 30; n++) {
    const std::wstring to = path + L".old" + std::to_wstring(n);
    delete_file(to.c_str());
    if (exists(to) || !MoveFileExW(path.c_str(), to.c_str(), 0)) continue;
    if (aside) *aside = to;
    else if (!delete_file(to.c_str())) MoveFileExW(to.c_str(), nullptr, MOVEFILE_DELAY_UNTIL_REBOOT);
    return true;
  }
  return false;
}
// Puts source under the name target in the Fonts folder. The new file is written whole beside the name first and
// checked byte for byte (by its hash); only then is a file already there renamed aside and the new one given the
// name. A run cut short at any point leaves the name holding the old file or the new one, never half a file.
static bool place_font(const std::wstring &source, const std::wstring &source_hash, const std::wstring &target) {
  const std::wstring fresh = target + L".new";
  delete_file(fresh.c_str());
  if (source_hash.empty() || !CopyFileW(source.c_str(), fresh.c_str(), TRUE) || file_hash(fresh) != source_hash) {
    const DWORD error = GetLastError();
    delete_file(fresh.c_str());
    log(L"font: could not write %ls (error %lu)", fresh.c_str(), error);
    return false;
  }
  std::wstring aside;
  if (free_font_name(target, &aside) && MoveFileExW(fresh.c_str(), target.c_str(), 0)) {
    if (!aside.empty() && !delete_file(aside.c_str())) MoveFileExW(aside.c_str(), nullptr, MOVEFILE_DELAY_UNTIL_REBOOT);
    return true;
  }
  const DWORD error = GetLastError();
  if (!aside.empty() && !exists(target)) MoveFileExW(aside.c_str(), target.c_str(), 0);
  delete_file(fresh.c_str());
  log(L"font: could not put the font under its name %ls (error %lu)", target.c_str(), error);
  return false;
}
// The name "RLI Sans (TrueType)" in Windows' list of fonts. What it said before the keyboard wrote it is written
// down (another file, no such name, or this file already) and is what removal puts back.
static bool font_listed() { return _wcsicmp(machine_sz(FONT_LIST, FONT_NAME).c_str(), FONT_FILE) == 0; }
static bool list_font() {
  bool named = false;
  const std::wstring before = machine_sz(FONT_LIST, FONT_NAME, &named);
  const DWORD was = !named ? NAME_WAS_ABSENT : _wcsicmp(before.c_str(), FONT_FILE) == 0 ? NAME_WAS_THIS : NAME_WAS_OTHER;
  if (was == NAME_WAS_OTHER) {                                    // also a name the person has pointed elsewhere since
    set_sz(HKEY_LOCAL_MACHINE, KEY, FONT_NAME_BEFORE, before); set_machine_dword(FONT_NAME_KEPT, was);
  } else if (get_dword(HKEY_LOCAL_MACHINE, KEY, FONT_NAME_KEPT) == NAME_UNSEEN) set_machine_dword(FONT_NAME_KEPT, was);
  if (named && _wcsicmp(before.c_str(), FONT_FILE) == 0) return true;
  HKEY k;
  if (RegOpenKeyExW(HKEY_LOCAL_MACHINE, FONT_LIST, 0, KEY_SET_VALUE, &k) != ERROR_SUCCESS) return false;
  const bool ok = RegSetValueExW(k, FONT_NAME, 0, REG_SZ, (const BYTE *)FONT_FILE, sizeof FONT_FILE) == ERROR_SUCCESS;
  RegCloseKey(k);
  return ok;
}
// Removal. file_stays: a font file (the person's) is under the name afterwards. A name the person has pointed
// elsewhere since is theirs and is not touched.
static void unlist_font(bool file_stays) {
  if (!font_listed()) return;
  const DWORD was = get_dword(HKEY_LOCAL_MACHINE, KEY, FONT_NAME_KEPT);
  if (was == NAME_WAS_OTHER) {
    const std::wstring before = machine_sz(KEY, FONT_NAME_BEFORE);
    if (!before.empty()) { set_sz(HKEY_LOCAL_MACHINE, FONT_LIST, FONT_NAME, before); return; }
  }
  if (was == NAME_WAS_ABSENT || !file_stays) delete_machine_value(FONT_LIST, FONT_NAME);
}
static bool font_released(const std::wstring &hash) {
  for (const wchar_t *h : FONT_RELEASED) if (hash == h) return true;
  return false;
}

// The file under the name while a copy of the person's font is kept: the keyboard's own if it is the file Setup
// noted (the note is written before the kept copy gets its name). Only if that note is gone does the file itself
// decide, and then only the keyboard's current version counts.
static bool ours_beside_kept(const std::wstring &there, const std::wstring &put, const std::wstring &own, const std::wstring &held) {
  if (there.empty() || there == held) return false;
  return there == (put.empty() ? own : put);
}

// Setup runs this on an update, before it replaces the keyboard's folder copy, and notes afterwards (FontRules)
// that the rules below are in force. Versions from before ownership was written down always wrote their own font
// into the Fonts folder; the file there is taken as the keyboard's own only when it is byte for byte that version's
// own copy, or carries that version's mark and is one of the files a release installed. Anything else under the
// name is the person's. Once FontRules is noted, a folder copy or a mark proves nothing by itself.
static int claim_font() {
  std::wstring earlier, installed, kept;
  if (!font_paths(earlier, installed, kept)) return 2;
  const std::wstring there = file_hash(installed);
  if (there.empty() || !noted_font(there).empty() || exists(kept)) return 0;
  const DWORD owner = get_dword(HKEY_LOCAL_MACHINE, KEY, FONT_OWNER);
  if (owner == FONT_THEIRS_SAME || owner == FONT_THEIRS_KEPT) return 0;
  const bool marked = owner == FONT_OURS || get_dword(HKEY_LOCAL_MACHINE, KEY, FONT_FILE) == 1;
  const bool before_rules = get_dword(HKEY_LOCAL_MACHINE, KEY, L"FontRules") != 1;
  // Setup itself added the font when this program could not (FontBySetup): it is the folder copy of that run.
  const bool by_setup = owner == FONT_OURS && get_dword(HKEY_LOCAL_MACHINE, KEY, L"FontBySetup") == 1;
  const std::wstring own = file_hash(earlier);
  if (((before_rules || by_setup) && !own.empty() && own == there) || (before_rules && marked && font_released(there))) {
    set_font_owner(FONT_OURS, there);
    log(L"font: the copy the earlier version installed is written down as the keyboard's own");
  } else if (marked) {
    set_font_owner(FONT_UNDECIDED, L"");
    log(L"font: the copy in the Fonts folder is not one the keyboard installed; it is the person's");
  }
  return 0;
}
static void ensure_font(bool admin) {
  std::wstring ours, installed, kept;
  if (!font_paths(ours, installed, kept)) return;
  const std::wstring own = file_hash(ours);
  if (own.empty()) { log(L"font: own copy not found (%ls)", ours.c_str()); return; }
  std::wstring there = file_hash(installed);
  // An uninstall since the last restart may have marked these names for removal at the next restart.
  const bool was_to_go = admin && restart_list_without({installed}) > 0;
  if (admin) restart_list_without({ours, kept});
  if (there.empty() && exists(installed)) { log(L"font: %ls cannot be read; left as it is", installed.c_str()); admin = false; }
  if (admin) {
    DWORD owner = get_dword(HKEY_LOCAL_MACHINE, KEY, FONT_OWNER);
    std::wstring put = noted_font(there);                        // the file Setup put there, if it did
    const std::wstring held = file_hash(kept);
    const bool keeping = exists(kept);
    if (owner == FONT_OURS && !there.empty() && there != put) {
      // Written down as the keyboard's, but no longer the file Setup put there (or Setup never noted which file it
      // was): the person's from now on, and so is its name in Windows' list of fonts.
      log(L"font: the copy in the Fonts folder is not the one the keyboard installed; it is the person's now");
      set_font_owner(owner = FONT_UNDECIDED, put = L"");
      if (font_listed()) set_machine_dword(FONT_NAME_KEPT, NAME_WAS_THIS);
    }
    if (owner == FONT_UNDECIDED && !keeping && was_to_go && font_released(there)) {
      // An earlier version's uninstaller had marked this file for removal: it is that version's own font.
      set_font_owner(owner = FONT_OURS, put = there);
    }
    if (there.empty()) {
      // No font under the name: the keyboard's goes there. With a copy of the person's kept, that stays the plan
      // for removal; otherwise the font is the keyboard's own.
      if (update_own_font(ours, own, installed)) { there = own; set_font_owner(keeping ? FONT_THEIRS_KEPT : FONT_OURS, own); }
    } else if (keeping) {
      // A copy of the person's font is kept.
      if (ours_beside_kept(there, put, own, held)) {
        // The keyboard's own file is under the name: brought up to date, and noted (again, if the note was lost).
        set_font_owner(FONT_THEIRS_KEPT, there);
        if (there != own && update_own_font(ours, own, installed)) there = own;
      } else if (there == held && there != own) {
        // Still the person's font: the keyboard's version could not take its place last time and is tried again.
        set_font_owner(FONT_THEIRS_KEPT, own);
        if (place_font(ours, own, installed)) there = own;
        else set_font_owner(FONT_THEIRS_KEPT, held);               // nothing of the keyboard's is under the name
      } else {
        // A font the person installed since. Nothing of the keyboard's is under the name, and the note says so.
        if (!held.empty() && there != held) set_font_owner(FONT_THEIRS_KEPT, held);
        if (there != own) log(L"font: another version is there and one is kept already; left as it is");
      }
    } else if (owner == FONT_OURS) {
      // The keyboard's own file of an earlier version: brought up to date.
      if (there != own && update_own_font(ours, own, installed)) there = own;
    } else if (there == own) {
      if (owner != FONT_THEIRS_SAME) { set_font_owner(FONT_THEIRS_SAME, L""); log(L"font: the same version was already installed; it is left as the person's own"); }
    } else {
      // Another version under the same name, from elsewhere: kept byte for byte, then the keyboard's version takes
      // its place. If keeping fails the font that is there is left as it is.
      // The copy is written under a working name and gets its real name only once it is whole, and only after
      // the note of which file is the keyboard's has been written: a run cut short anywhere leaves either no kept
      // copy or a whole one with its note.
      const std::wstring part = kept + L".part";
      delete_file(part.c_str());
      const bool was_listed_theirs = owner == FONT_THEIRS_SAME && font_listed();
      if (CopyFileW(installed.c_str(), part.c_str(), TRUE) && file_hash(part) == there) {
        set_font_owner(FONT_THEIRS_KEPT, own);
        if (was_listed_theirs) set_machine_dword(FONT_NAME_KEPT, NAME_WAS_THIS);
        if (MoveFileExW(part.c_str(), kept.c_str(), 0)) {
          log(L"font: a different copy from elsewhere was there; kept to be put back on removal");
          if (place_font(ours, own, installed)) there = own;
          else set_font_owner(FONT_THEIRS_KEPT, there);            // nothing of the keyboard's is under the name
        } else {
          const DWORD error = GetLastError();
          set_font_owner(owner, L""); delete_file(part.c_str());
          log(L"font: the copy from elsewhere could not be kept (error %lu); left as it is", error);
        }
      } else {
        const DWORD error = GetLastError();
        delete_file(part.c_str());
        log(L"font: the copy from elsewhere could not be kept (error %lu); left as it is", error);
      }
    }
  }
  const bool same = there == own;
  if (same && font_listed() && !admin) { log(L"font: RLI Sans installed and current"); return; }
  bool loaded = same && admin && list_font() && AddFontResourceW(installed.c_str()) > 0;
  if (!loaded) loaded = AddFontResourceW(ours.c_str()) > 0;      // this session: from the keyboard's own folder
  DWORD_PTR r;
  SendMessageTimeoutW(HWND_BROADCAST, WM_FONTCHANGE, 0, 0, SMTO_ABORTIFHUNG, 2000, &r);
  log(L"font: Fonts folder copy %ls; %ls", same ? L"current" : L"missing or different", loaded ? L"loaded, programs told" : L"could NOT be loaded");
}
// The uninstaller runs this (administrator) while the keyboard's folder is still there. Only a file that still is
// the one Setup put in the Fonts folder is taken out. A kept copy of the person's font goes back under the name and
// is given up only when that same font is under the name, checked byte for byte; in every other case it stays.
// Returns 0 when nothing of the font's is left to do; otherwise the uninstaller leaves what is written down about
// the font in place, so that a later Setup or removal still knows whose each file is.
static int remove_font() {
  std::wstring ours, installed, kept;
  if (!font_paths(ours, installed, kept)) return 2;
  RemoveFontResourceW(ours.c_str());
  const DWORD owner = get_dword(HKEY_LOCAL_MACHINE, KEY, FONT_OWNER);
  const std::wstring own = file_hash(ours), there = file_hash(installed), held = file_hash(kept);
  const std::wstring put = noted_font(there);
  delete_file((installed + L".new").c_str());                     // left by a run that was cut short
  delete_file((kept + L".part").c_str());
  if (there.empty() && exists(installed)) {
    log(L"font: %ls cannot be read now; nothing of the font is changed", installed.c_str());
    return 1;
  }
  // unfinished: something of the keyboard's, or a kept copy, is still there. name_stays: the name in Windows' list
  // belongs to a font the person put there after the keyboard came.
  bool unfinished = false, name_stays = false, file_stays = !there.empty();
  if (exists(kept)) {
    if (held.empty()) {
      unfinished = true;
      log(L"font: the kept copy cannot be read now; nothing of the font is changed (%ls)", kept.c_str());
    } else if (there == held) {
      set_font_owner(FONT_THEIRS_KEPT, held);                     // the person's font is under its name already
      unfinished = !delete_file(kept.c_str());
      log(L"font: the copy that was there before the keyboard is under its name");
    } else if (there.empty() || ours_beside_kept(there, put, own, held)) {
      if (place_font(kept, held, installed)) {
        // Noted first: should the kept copy not go now, the next run finds the person's font under its name.
        set_font_owner(FONT_THEIRS_KEPT, held);
        unfinished = !delete_file(kept.c_str());
        AddFontResourceW(installed.c_str());
        file_stays = true;
        log(L"font: the copy that was there before the keyboard is back");
      } else {
        unfinished = true;
        log(L"font: the copy that was there before the keyboard could not be put back now; it stays at %ls", kept.c_str());
      }
    } else {
      // Neither the keyboard's nor the kept font: one the person installed since. Both of their fonts stay.
      unfinished = name_stays = true;
      set_font_owner(FONT_THEIRS_KEPT, held);                     // nothing of the keyboard's is under the name
      log(L"font: the font in the Fonts folder is the person's own; left as it is. Their earlier one stays at %ls", kept.c_str());
    }
  } else if (owner == FONT_OURS && !there.empty() && there == (put.empty() ? own : put)) {
    unfinished = !free_font_name(installed);
    file_stays = unfinished;
    log(L"font: the keyboard's font %ls", unfinished ? L"could not be taken out (a program holds it)" : L"is taken out");
  } else {
    name_stays = file_stays && (owner == FONT_OURS || (owner == FONT_THEIRS_SAME && there != own));
    log(L"font: nothing of the keyboard's in the Fonts folder");
  }
  if (!unfinished && !name_stays) unlist_font(file_stays);
  if (!unfinished) forget_font_notes();                           // nothing written down outlives a finished removal
  DWORD_PTR r;
  SendMessageTimeoutW(HWND_BROADCAST, WM_FONTCHANGE, 0, 0, SMTO_ABORTIFHUNG, 2000, &r);
  return unfinished ? 1 : 0;
}

int WINAPI wWinMain(HINSTANCE, HINSTANCE, PWSTR args, int) {
  if (args && wcsstr(args, L"--keep-files")) return keep_files(wcsstr(args, L"--keep-files"));
  if (args && wcsstr(args, L"--claim-font")) return claim_font();
  if (args && wcsstr(args, L"--remove-font")) return remove_font();
  bool setup = args && wcsstr(args, L"--setup");
  bool remove = args && wcsstr(args, L"--remove");
  // One run at a time for a person: Setup, a sign-in and the uninstaller can start this program close together, and
  // two runs changing the list at once could undo each other's work.
  // Setup runs it with administrator rights and a sign-in without, so the lock is open to both.
  SECURITY_ATTRIBUTES sa = {}; sa.nLength = sizeof sa;
  PSECURITY_DESCRIPTOR sd = nullptr;
  if (ConvertStringSecurityDescriptorToSecurityDescriptorW(L"D:(A;;GA;;;IU)(A;;GA;;;SY)(A;;GA;;;BA)S:(ML;;NW;;;ME)", SDDL_REVISION_1, &sd, nullptr))
    sa.lpSecurityDescriptor = sd;
  HANDLE turn = CreateMutexW(sd ? &sa : nullptr, FALSE, L"Local\\RohingyaPhoneticKeyboard.ListHelper");
  const DWORD turn_error = turn ? 0 : GetLastError();
  if (sd) LocalFree(sd);
  bool waited_out = false;
  if (turn) {
    DWORD w = WaitForSingleObject(turn, 300000);
    waited_out = w != WAIT_OBJECT_0 && w != WAIT_ABANDONED;
  }
  wchar_t sys[MAX_PATH]; GetSystemDirectoryW(sys, MAX_PATH);
  HMODULE dll = LoadLibraryW((std::wstring(sys) + L"\\input.dll").c_str());   // full path: never a planted copy
  if (dll) {
    g_install = (InstallFn)GetProcAddress(dll, "InstallLayoutOrTip");
    g_enum = (EnumFn)GetProcAddress(dll, "EnumEnabledLayoutOrTip");
  }
  log(L"---- %ls (input.dll %ls)", remove ? L"remove" : setup ? L"setup" : L"sign-in", (g_install && g_enum) ? L"OK" : L"MISSING");
  if (!turn) log(L"one-at-a-time lock not available (error %lu); going on without it", turn_error);
  // A sign-in run that had to wait while the keyboard was removed (Setup starts one through Explorer as it ends) must
  // not put the keyboard back. Setup writes the Run entry before it starts that run and the uninstaller takes the entry
  // out before its own, so without the entry there is no keyboard to look after.
  if (!setup && !remove && !starts_at_sign_in()) { log(L"the keyboard is no longer installed: nothing added"); return 0; }
  if (!remove) ensure_font(setup);
  if (!g_install || !g_enum) return 2;
  if (waited_out && !remove) { log(L"another run for this person did not finish in time; the next sign-in tries again"); return 1; }

  if (remove) {
    wchar_t me[MAX_PATH]; DWORD n = GetModuleFileNameW(nullptr, me, MAX_PATH);   // a font loaded for the session
    if (n && n < MAX_PATH) {
      std::wstring ours(me); ours = ours.substr(0, ours.find_last_of(L'\\') + 1) + L"fonts\\RLISans-Regular.ttf";
      RemoveFontResourceW(ours.c_str());
    }
    std::vector<LANGID> own_ids;
    for (auto &p : ours_in_list()) {
      if (p.langid != 0x0409) own_ids.push_back(p.langid);
      BOOL ok = g_install(p.szId, ILOT_UNINSTALL); log(L"removed %ls: %d", p.szId, ok);
    }
    Sleep(500);
    // Windows leaves a plain US keyboard on the lent language number when its only keyboard goes; take it off too,
    // so no empty entry stays behind.
    take_off_plain_layouts(own_ids);
    HKEY k;
    if (RegOpenKeyExW(HKEY_CURRENT_USER, KEY, 0, KEY_SET_VALUE, &k) == ERROR_SUCCESS) {
      RegDeleteValueW(k, L"KeyboardOnEnglish"); RegDeleteValueW(k, L"KeyboardOwnLanguage"); RegDeleteValueW(k, L"KeyboardOnRohingya"); RegDeleteValueW(k, L"LanguageRefusedBuild"); RegCloseKey(k);
    }
    restore_ctrl_shift();
    // Windows keeps a note per person for a keyboard that was in the list (switched on or off). The note of this
    // keyboard goes with it; the notes of every other keyboard are left as they are.
    const std::wstring note = std::wstring(L"Software\\Microsoft\\CTF\\TIP\\") + std::wstring(TIPGUIDS, 38);
    const LSTATUS gone = RegDeleteTreeW(HKEY_CURRENT_USER, note.c_str());
    log(L"this person's note of the keyboard: %ls", gone == ERROR_SUCCESS ? L"removed" : gone == ERROR_FILE_NOT_FOUND ? L"none" : L"could not be removed");
    log_list(L"after");
    return 0;
  }

  // Set up before: only checked, because Windows can drop the keyboard from the list later (for example when it
  // re-creates the lent language entry). If it is no longer there, it is added again below. A person set up by an
  // earlier version (keyboard on Windows' placeholder entry) is not "set up" yet: the keyboard is moved once.
  if (!setup && get_dword(HKEY_CURRENT_USER, KEY, L"KeyboardOnRohingya") == 1) {
    const LANGID number = rohingya_number();
    if (number && in_list_as(number)) {
      take_off_plain_layouts({number});                           // a plain keyboard Windows put back is taken off again
      log(L"already set up for this person");
      return 0;
    }
    log(L"set up before, but no longer under Rohingya in the list: adding it again");
  }
  log_list(L"before");
  const LANGID EN = 0x0409;
  auto own = [](const LAYOUTORTIPPROFILE &p) { return p.langid != EN; };
  auto has_own = [&]() { for (auto &p : ours_in_list()) if (own(p)) return true; return false; };
  auto take_off_english = [&]() {
    for (auto &p : ours_in_list()) if (!own(p)) { BOOL r = g_install(p.szId, ILOT_UNINSTALL); log(L"taken off English: %ls: %d", p.szId, r); }
  };
  // 1. The Rohingya language. It is added while a keyboard an earlier version left on Windows' placeholder entry
  //    stays where it is, so there is no moment without the keyboard; Windows then lends Rohingya the next free
  //    number (measured 1 Jan 2027: 0x2400 beside a placeholder on 0x2000, typing works there). The keyboard comes
  //    off the earlier entry only after it is confirmed under Rohingya.
  //    A Windows that did not keep the language is remembered by its build; Setup always tries.
  LANGID rohingya = rohingya_number();
  std::vector<LANGID> vacated;
  std::wstring added;
  const DWORD build = windows_build();
  const bool refused_before = !setup && build && get_dword(HKEY_CURRENT_USER, KEY, L"LanguageRefusedBuild") == build;
  if (!rohingya && refused_before) log(L"language: not kept by this Windows before (build %lu); not tried again", build);
  bool was_named = false;                                         // see name_language: never defined before the adding
  if (!rohingya && setup) {
    wchar_t named[16]; DWORD bytes = sizeof named;
    was_named = RegGetValueW(HKEY_LOCAL_MACHINE, KEY, L"NamedLanguage", RRF_RT_REG_SZ, nullptr, named, &bytes) == ERROR_SUCCESS;
    unname_language();
  }
  if (!rohingya && !refused_before) {
    bool refused = false;
    rohingya = add_rohingya_language(&added, &refused);
    if (!rohingya && refused) set_dword(L"LanguageRefusedBuild", build);
  }
  bool ok = false;
  if (rohingya) {
    ok = in_list_as(rohingya) || try_install(rohingya);
    if (ok) {                                                     // one entry only: ours comes off every other lent number
      for (auto &p : ours_in_list())
        if (own(p) && p.langid != rohingya) {
          BOOL r = g_install(p.szId, ILOT_UNINSTALL); log(L"taken off %ls: %d", p.szId, r);
          vacated.push_back(p.langid);
        }
      if (!vacated.empty()) Sleep(1500);                          // Windows puts its plain keyboard on a vacated entry a moment later
      take_off_plain_layouts(vacated);
    } else if (!added.empty()) {                                  // Windows refused the keyboard there: no empty language stays
      ListResult r = run_list_command(added.c_str(), false);
      log(L"language %ls taken out again (keyboard refused under it): %ls", added.c_str(), r == LIST_DONE ? L"done" : L"failed");
      set_dword(L"LanguageRefusedBuild", build);
      rohingya = 0;
    }
  }
  // 2. Windows did not keep the language, or refused the keyboard under it: the route of the earlier versions.
  if (!ok) ok = has_own();
  if (!ok) {
    std::vector<LANGID> tries;
    auto add = [&](LANGID id) { if (id && id != EN) { for (LANGID t : tries) if (t == id) return; tries.push_back(id); } };
    add((LANGID)get_dword(HKEY_LOCAL_MACHINE, KEY, L"LangId"));
    add(0x2000);
    for (LANGID id : tries) if ((ok = try_install(id) && has_own())) break;
  }
  if (ok) {
    take_off_english();
    std::vector<LANGID> own_ids;
    for (auto &p : ours_in_list()) if (own(p)) own_ids.push_back(p.langid);
    take_off_plain_layouts(own_ids);
    log(rohingya && in_list_as(rohingya) ? L"in the list under the Rohingya language" : L"in the list on its own entry (Windows' placeholder name)");
  } else if (!ours_in_list().empty()) {
    ok = true;                                                    // keep the working entry rather than none
    log(L"own language not accepted: kept under English (United States)");
  } else {
    ok = try_install(EN);                                         // last resort: never leave the person without it
  }
  log_list(L"after");
  if (ours_in_list().empty()) ok = false;
  if (!ok) {
    HKEY k;                                                       // an earlier "done" must not stop the next try
    if (RegOpenKeyExW(HKEY_CURRENT_USER, KEY, 0, KEY_SET_VALUE, &k) == ERROR_SUCCESS) {
      RegDeleteValueW(k, L"KeyboardOwnLanguage"); RegDeleteValueW(k, L"KeyboardOnRohingya"); RegCloseKey(k);
    }
    log(L"NOT in the list; will try again at the next sign-in");
    return 1;
  }
  // Ctrl+Shift only needs to be free while the keyboard shares English with the US keyboard.
  bool on_english = false;
  for (auto &p : ours_in_list()) if (!own(p)) on_english = true;
  if (on_english) free_ctrl_shift(); else restore_ctrl_shift();
  HKEY k;
  if (RegOpenKeyExW(HKEY_CURRENT_USER, KEY, 0, KEY_SET_VALUE, &k) == ERROR_SUCCESS) { RegDeleteValueW(k, L"KeyboardOnEnglish"); RegCloseKey(k); }
  set_dword(L"KeyboardOwnLanguage", 1);
  // Done for this person only when the keyboard stands under Rohingya; otherwise the next sign-in tries again.
  if (rohingya && in_list_as(rohingya)) {
    bool elsewhere = false;                                       // still on an earlier entry too: the next sign-in moves it
    for (auto &p : ours_in_list()) if (own(p) && p.langid != rohingya) elsewhere = true;
    if (!elsewhere) set_dword(L"KeyboardOnRohingya", 1);
    if (RegOpenKeyExW(HKEY_CURRENT_USER, KEY, 0, KEY_SET_VALUE, &k) == ERROR_SUCCESS) { RegDeleteValueW(k, L"LanguageRefusedBuild"); RegCloseKey(k); }
    std::wstring tag;
    if (setup && rohingya_number(&tag) && _wcsicmp(tag.c_str(), L"rhg-Zzzz") == 0) { name_language(tag); was_named = false; }
  }
  if (was_named) name_language(L"rhg-Zzzz");                      // taken out above and not put back: the other people keep it
  return 0;
}
