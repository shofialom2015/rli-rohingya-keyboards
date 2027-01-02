#pragma once
#include <cstdint>
#include <cstring>
#include <cwchar>
#include <cstdarg>
#include <string>
#include <map>
#include <vector>
typedef uint32_t DWORD; typedef uint16_t LANGID; typedef int BOOL; typedef unsigned int UINT; typedef long LONG; typedef uint8_t BYTE;
typedef const wchar_t *LPCWSTR; typedef wchar_t *PWSTR; typedef wchar_t WCHAR; typedef void *HANDLE; typedef void *HMODULE; typedef void *HINSTANCE;
typedef struct { const char *k; } *HKEY; typedef long HRESULT; typedef void *FARPROC;
struct GUID { uint32_t a; uint16_t b, c; uint8_t d[8]; }; typedef GUID CLSID;
inline bool IsEqualGUID(const GUID &x, const GUID &y) { return !memcmp(&x, &y, sizeof x); }
struct SYSTEMTIME { int wYear, wMonth, wDayOfWeek, wDay, wHour, wMinute, wSecond, wMilliseconds; };
#define TRUE 1
#define FALSE 0
#define WINAPI
#define MAX_PATH 260
#define ERROR_SUCCESS 0
#define KEY_SET_VALUE 2
#define KEY_READ 0x20019
#define KEY_QUERY_VALUE 1
#define REG_MULTI_SZ 7
#define REG_DWORD 4
#define RRF_RT_REG_DWORD 0x18
#define RRF_RT_REG_SZ 0x02
#define REG_SZ 1
#define SPI_SETLANGTOGGLE 0x005B
#define CP_UTF8 65001
#define FILE_APPEND_DATA 4
#define FILE_SHARE_READ 1
#define FILE_SHARE_WRITE 2
#define OPEN_ALWAYS 4
#define FILE_ATTRIBUTE_NORMAL 0x80
#define INVALID_HANDLE_VALUE ((HANDLE)-1)
#define CSIDL_COMMON_APPDATA 0x23
#define SUCCEEDED(x) ((x) >= 0)
extern HKEY HKEY_CURRENT_USER, HKEY_LOCAL_MACHINE;
// fake world
struct World { std::map<std::wstring, DWORD> hkcu, hklm; std::map<std::wstring, std::wstring> sz; std::vector<std::wstring> log; int langToggle = 0;
  // Fonts: files on disk (path -> bytes), fonts loaded for the session, whether the program runs as administrator,
  // a Fonts folder file Windows holds open (cannot be written), and WM_FONTCHANGE broadcasts.
  std::map<std::wstring, std::string> files; std::vector<std::wstring> loaded; bool admin = false; bool fontLocked = false; int fontChange = 0; };
extern World W;
std::wstring keyname(const wchar_t *k, const wchar_t *v);
inline LONG RegGetValueW(HKEY root, LPCWSTR key, LPCWSTR name, DWORD type, void *, void *data, DWORD *size) {
  if (type == RRF_RT_REG_SZ) {
    if (root != HKEY_CURRENT_USER && !wcsstr(key, L"CurrentVersion\\Fonts")) return 2;
    auto it = W.sz.find(keyname(key, name)); if (it == W.sz.end()) return 2;
    if ((it->second.size() + 1) * sizeof(wchar_t) > *size) return 234; wcscpy((wchar_t *)data, it->second.c_str()); return 0; }
  auto &m = root == HKEY_CURRENT_USER ? W.hkcu : W.hklm; auto it = m.find(keyname(key, name));
  if (it == m.end()) return 2; *(DWORD *)data = it->second; return 0; }
inline LONG RegCreateKeyExW(HKEY, LPCWSTR key, DWORD, void *, DWORD, DWORD, void *, HKEY *out, void *) { static thread_local std::wstring cur; cur = key; *out = (HKEY)&cur; return 0; }
inline LONG RegOpenKeyExW(HKEY root, LPCWSTR key, DWORD, DWORD access, HKEY *out) {
  if (root == HKEY_LOCAL_MACHINE && (access & KEY_SET_VALUE) && !W.admin) return 5;   // access denied without administrator rights
  static std::wstring cur; cur = key; *out = (HKEY)&cur; return 0; }
inline LONG RegSetValueExW(HKEY k, LPCWSTR name, DWORD, DWORD type, const BYTE *d, DWORD) {
  if (type == REG_SZ) { W.sz[keyname(((std::wstring *)k)->c_str(), name)] = (const wchar_t *)d; return 0; }
  W.hkcu[keyname(((std::wstring *)k)->c_str(), name)] = *(const DWORD *)d; return 0; }
inline LONG RegDeleteValueW(HKEY k, LPCWSTR name) { auto n = keyname(((std::wstring *)k)->c_str(), name); W.hkcu.erase(n); W.sz.erase(n); return 0; }
inline LONG RegCloseKey(HKEY) { return 0; }
// The person's list (User Profile): one language key; a value exists for every keyboard that is really in the list.
bool fake_person_list_has(const wchar_t *id);
inline LONG RegEnumKeyExW(HKEY, DWORD i, wchar_t *name, DWORD *len, void *, void *, void *, void *) {
  if (i > 0) return 259; wcscpy(name, L"lang"); *len = 4; return 0; }
inline LONG RegQueryValueExW(HKEY, LPCWSTR name, void *, void *, void *, void *) { return fake_person_list_has(name) ? 0 : 2; }
inline void GetLocalTime(SYSTEMTIME *t) { memset(t, 0, sizeof *t); }
inline BOOL GetUserNameW(wchar_t *b, DWORD *) { wcscpy(b, L"tester"); return 1; }
inline int WideCharToMultiByte(UINT, DWORD, LPCWSTR, int, char *, int, void *, void *) { return 0; }
inline DWORD GetEnvironmentVariableW(LPCWSTR, wchar_t *, DWORD) { return 0; }
inline HRESULT SHGetFolderPathW(void *, int, void *, DWORD, wchar_t *) { return -1; }
inline BOOL CreateDirectoryW(LPCWSTR, void *) { return 0; }
#define GENERIC_READ 0x80000000u
#define FILE_SHARE_DELETE 4
#define OPEN_EXISTING 3
#define HWND_BROADCAST ((HWND)0xffff)
#define WM_FONTCHANGE 0x001D
#define SMTO_ABORTIFHUNG 2
typedef void *HWND; typedef uintptr_t DWORD_PTR; typedef uintptr_t WPARAM; typedef intptr_t LPARAM; typedef intptr_t LRESULT;
union LARGE_INTEGER { long long QuadPart; };
struct FakeFile { std::string data; };
inline HANDLE CreateFileW(LPCWSTR name, DWORD access, DWORD, void *, DWORD, DWORD, void *) {
  if (access != GENERIC_READ) return INVALID_HANDLE_VALUE;   // the log is not kept in the simulation
  auto it = W.files.find(name); if (it == W.files.end()) return INVALID_HANDLE_VALUE;
  return new FakeFile{it->second}; }
inline BOOL GetFileSizeEx(HANDLE h, LARGE_INTEGER *s) { s->QuadPart = (long long)((FakeFile *)h)->data.size(); return 1; }
inline BOOL ReadFile(HANDLE h, void *b, DWORD n, DWORD *got, void *) {
  auto &d = ((FakeFile *)h)->data; *got = n < d.size() ? n : (DWORD)d.size(); memcpy(b, d.data(), *got); return 1; }
inline DWORD GetModuleFileNameW(HMODULE, wchar_t *b, DWORD n) { wcsncpy(b, L"C:\\Program Files\\RLI\\RLIRohingyaPhoneticAddLanguage.exe", n); return (DWORD)wcslen(b); }
inline UINT GetWindowsDirectoryW(wchar_t *b, UINT) { wcscpy(b, L"C:\\Windows"); return 10; }
inline DWORD GetLastError() { return 5; }
inline BOOL CopyFileW(LPCWSTR from, LPCWSTR to, BOOL) {
  if (!W.admin || W.fontLocked || !W.files.count(from)) return 0; W.files[to] = W.files[from]; return 1; }
inline int AddFontResourceW(LPCWSTR p) { if (!W.files.count(p)) return 0; W.loaded.push_back(p); return 1; }
inline BOOL RemoveFontResourceW(LPCWSTR p) { for (size_t i = 0; i < W.loaded.size(); i++) if (W.loaded[i] == p) { W.loaded.erase(W.loaded.begin() + i); return 1; } return 0; }
inline LRESULT SendMessageTimeoutW(HWND, UINT m, WPARAM, LPARAM, UINT, UINT, DWORD_PTR *) { if (m == WM_FONTCHANGE) W.fontChange++; return 1; }
#define _wcsicmp wcscasecmp
inline BOOL WriteFile(HANDLE, const void *, DWORD, DWORD *, void *) { return 0; }
inline BOOL CloseHandle(HANDLE) { return 1; }
inline UINT GetSystemDirectoryW(wchar_t *b, UINT) { wcscpy(b, L"C:\\Windows\\System32"); return 19; }
HMODULE LoadLibraryW(LPCWSTR); FARPROC GetProcAddress(HMODULE, const char *);
inline void Sleep(DWORD) {}
inline BOOL SystemParametersInfoW(UINT a, UINT, void *, UINT) { if (a == SPI_SETLANGTOGGLE) W.langToggle++; return 1; }
#define _snwprintf swprintf
inline int _vsnwprintf(wchar_t *b, size_t n, const wchar_t *f, va_list a) { int r = vswprintf(b, n, f, a); W.log.push_back(b); return r; }
