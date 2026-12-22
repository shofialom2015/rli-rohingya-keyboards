#include "windows.h"
World W; HKEY HKEY_CURRENT_USER = (HKEY)1, HKEY_LOCAL_MACHINE = (HKEY)2;
std::wstring keyname(const wchar_t *k, const wchar_t *v) { return std::wstring(k) + L"|" + v; }
#include "../../addlang.cpp"
#include <cstdio>
#include <set>
struct Entry { LANGID id; bool ours; };
static std::vector<Entry> L; static int accept = 2; static std::set<LANGID> refuse; static bool bytesMode = true; static int installCalls = 0;
static BOOL WINAPI fInstall(LPCWSTR psz, DWORD flags) {
  installCalls++;
  std::wstring s = psz; int form = s.rfind(L"0x", 0) == 0 ? 1 : 0; std::wstring h = form ? s.substr(2, 4) : s.substr(0, 4);
  if (s.find(TIPGUIDS) == std::wstring::npos) return FALSE;
  LANGID id = (LANGID)wcstoul(h.c_str(), nullptr, 16);
  if (flags & 1) { for (size_t i = 0; i < L.size(); i++) if (L[i].ours && L[i].id == id) { L.erase(L.begin() + i); return TRUE; } return FALSE; }
  if (!(accept == 2 || accept == form) || refuse.count(id)) return form == 0 ? TRUE : FALSE;   // lies TRUE sometimes
  for (auto &e : L) if (e.ours && e.id == id) return TRUE;
  L.push_back({id, true}); return TRUE;
}
static UINT WINAPI fEnum(LPCWSTR, LPCWSTR, LPCWSTR, LAYOUTORTIPPROFILE *p, UINT len) {
  if (!p) return (UINT)L.size();
  UINT cap = bytesMode ? len / sizeof(LAYOUTORTIPPROFILE) : len; UINT n = 0;
  for (auto &e : L) { if (n >= cap) break; LAYOUTORTIPPROFILE &q = p[n++]; memset(&q, 0, sizeof q); q.langid = e.id;
    if (e.ours) { q.dwProfileType = 1; q.clsid = CLSID_RLI; q.guidProfile = PROFILE_RLI; swprintf(q.szId, MAX_PATH, L"%04X:%ls", e.id, TIPGUIDS); }
    else { q.dwProfileType = 2; swprintf(q.szId, MAX_PATH, L"%04X:%08X", e.id, e.id); } }
  return n;
}
HMODULE LoadLibraryW(LPCWSTR) { return (HMODULE)1; }
FARPROC GetProcAddress(HMODULE, const char *n) { return !strcmp(n, "InstallLayoutOrTip") ? (FARPROC)fInstall : (FARPROC)fEnum; }
static std::wstring show() { std::wstring s; for (auto &e : L) { wchar_t b[32]; swprintf(b, 32, L"%04X%ls ", e.id, e.ours ? L"*" : L""); s += b; } return s; }
static int fails = 0;
static void run(const char *name, std::vector<Entry> start, int acc, std::set<LANGID> ref, std::map<std::wstring, DWORD> hkcu, std::map<std::wstring, DWORD> hklm,
                const wchar_t *args, int wantRc, std::wstring want, int wantMarker, bool bytes = true) {
  L = start; accept = acc; refuse = ref; W = World(); W.hkcu = hkcu; W.hklm = hklm; bytesMode = bytes; g_install = nullptr; g_enum = nullptr;
  wchar_t a[64]; wcscpy(a, args);
  int rc = wWinMain(nullptr, nullptr, a, 0);
  DWORD m = W.hkcu.count(keyname(KEY, L"KeyboardOnEnglish")) ? W.hkcu[keyname(KEY, L"KeyboardOnEnglish")] : 0;
  bool ok = rc == wantRc && show() == want && (int)m == wantMarker;
  if (!ok) fails++;
  printf("%s %-34s rc=%d list=[%ls] marker=%u%s\n", ok ? "PASS" : "FAIL", name, rc, show().c_str(), m, ok ? "" : "  <-- want different");
  if (!ok) for (auto &l : W.log) printf("      %ls\n", l.c_str());
}
int main() {
  Entry US{0x0409, false}, UR{0x0420, false};
  std::wstring rk = std::wstring(UPROF) + L"\\rhg-Rohg";
  std::map<std::wstring, DWORD> none, rhgP = {{keyname(rk.c_str(), L"TransientLangId"), 0x2000}}, done = {{keyname(KEY, L"KeyboardOnEnglish"), 1}};
  run("clean, plain form", {US}, 0, {}, none, none, L"--setup", 0, L"0409 0409* ", 1);
  run("clean, only 0x form accepted", {US}, 1, {}, none, none, L"--setup", 0, L"0409 0409* ", 1);
  run("clean, items-mode buffer", {US, UR}, 2, {}, none, none, L"--setup", 0, L"0409 0420 0409* ", 1, false);
  run("already on English", {US, {0x0409, true}}, 2, {}, none, none, L"--setup", 0, L"0409 0409* ", 1);
  run("qaa entry -> English, qaa gone", {US, {0x2000, true}}, 2, {}, rhgP, none, L"--setup", 0, L"0409 0409* ", 1);
  run("qaa + only 0x form", {US, {0x2000, true}}, 1, {}, rhgP, none, L"--setup", 0, L"0409 0409* ", 1);
  run("English + qaa both -> qaa gone", {US, {0x0409, true}, {0x2000, true}}, 2, {}, none, none, L"", 0, L"0409 0409* ", 1);
  run("English refused, qaa kept", {US, {0x2000, true}}, 2, {0x0409}, rhgP, none, L"--setup", 0, L"0409 2000* ", 1);
  run("English refused, rhg number", {US}, 2, {0x0409}, rhgP, none, L"--setup", 0, L"0409 2000* ", 1);
  run("English refused, no rhg -> 2000", {US}, 2, {0x0409}, none, none, L"--setup", 0, L"0409 2000* ", 1);
  run("English+2000 refused, HKLM 2400", {US}, 2, {0x0409, 0x2000}, none, {{keyname(KEY, L"LangId"), 0x2400}}, L"--setup", 0, L"0409 2400* ", 1);
  run("everything refused -> rc 1, retry", {US}, 2, {0x0409, 0x2000, 0x2400, 0x2800, 0x2C00}, none, none, L"--setup", 1, L"0409 ", 0);
  run("sign-in, marker set -> nothing", {US}, 2, {}, done, none, L"", 0, L"0409 ", 1);
  run("sign-in, no marker -> added", {US}, 2, {}, none, none, L"", 0, L"0409 0409* ", 1);
  run("--setup ignores marker", {US}, 2, {}, done, none, L"--setup", 0, L"0409 0409* ", 1);
  run("remove", {US, {0x0409, true}, {0x2000, true}}, 2, {}, done, none, L"--remove", 0, L"0409 ", 0);
  printf("%s: %d failed\n", fails ? "FAILED" : "ALL PASS", fails);
  return fails;
}
