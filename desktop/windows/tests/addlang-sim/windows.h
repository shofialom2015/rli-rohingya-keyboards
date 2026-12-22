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
#define REG_DWORD 4
#define RRF_RT_REG_DWORD 0x18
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
struct World { std::map<std::wstring, DWORD> hkcu, hklm; std::vector<std::wstring> log; };
extern World W;
std::wstring keyname(const wchar_t *k, const wchar_t *v);
inline LONG RegGetValueW(HKEY root, LPCWSTR key, LPCWSTR name, DWORD, void *, void *data, DWORD *) {
  auto &m = root == HKEY_CURRENT_USER ? W.hkcu : W.hklm; auto it = m.find(keyname(key, name));
  if (it == m.end()) return 2; *(DWORD *)data = it->second; return 0; }
inline LONG RegCreateKeyExW(HKEY, LPCWSTR key, DWORD, void *, DWORD, DWORD, void *, HKEY *out, void *) { static thread_local std::wstring cur; cur = key; *out = (HKEY)&cur; return 0; }
inline LONG RegOpenKeyExW(HKEY, LPCWSTR key, DWORD, DWORD, HKEY *out) { static std::wstring cur; cur = key; *out = (HKEY)&cur; return 0; }
inline LONG RegSetValueExW(HKEY k, LPCWSTR name, DWORD, DWORD, const BYTE *d, DWORD) { W.hkcu[keyname(((std::wstring *)k)->c_str(), name)] = *(const DWORD *)d; return 0; }
inline LONG RegDeleteValueW(HKEY k, LPCWSTR name) { W.hkcu.erase(keyname(((std::wstring *)k)->c_str(), name)); return 0; }
inline LONG RegCloseKey(HKEY) { return 0; }
inline void GetLocalTime(SYSTEMTIME *t) { memset(t, 0, sizeof *t); }
inline BOOL GetUserNameW(wchar_t *b, DWORD *) { wcscpy(b, L"tester"); return 1; }
inline int WideCharToMultiByte(UINT, DWORD, LPCWSTR, int, char *, int, void *, void *) { return 0; }
inline DWORD GetEnvironmentVariableW(LPCWSTR, wchar_t *, DWORD) { return 0; }
inline HRESULT SHGetFolderPathW(void *, int, void *, DWORD, wchar_t *) { return -1; }
inline BOOL CreateDirectoryW(LPCWSTR, void *) { return 0; }
inline HANDLE CreateFileW(LPCWSTR, DWORD, DWORD, void *, DWORD, DWORD, void *) { return INVALID_HANDLE_VALUE; }
inline BOOL WriteFile(HANDLE, const void *, DWORD, DWORD *, void *) { return 0; }
inline BOOL CloseHandle(HANDLE) { return 1; }
inline UINT GetSystemDirectoryW(wchar_t *b, UINT) { wcscpy(b, L"C:\\Windows\\System32"); return 19; }
HMODULE LoadLibraryW(LPCWSTR); FARPROC GetProcAddress(HMODULE, const char *);
inline void Sleep(DWORD) {}
#define _snwprintf swprintf
inline int _vsnwprintf(wchar_t *b, size_t n, const wchar_t *f, va_list a) { int r = vswprintf(b, n, f, a); W.log.push_back(b); return r; }
