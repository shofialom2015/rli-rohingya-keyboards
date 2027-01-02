#include "windows.h"
World W; HKEY HKEY_CURRENT_USER = (HKEY)1, HKEY_LOCAL_MACHINE = (HKEY)2;
std::wstring keyname(const wchar_t *k, const wchar_t *v) { return std::wstring(k) + L"|" + v; }
#include "../../addlang.cpp"
#include <cstdio>
#include <set>
struct Entry { LANGID id; bool ours; DWORD klid = 0; bool ghost = false; };   // ghost: reported as on, not in the person's list
static std::vector<Entry> L; static int accept = 2; static std::set<LANGID> refuse; static bool bytesMode = true; static int installCalls = 0;
static BOOL WINAPI fInstall(LPCWSTR psz, DWORD flags) {
  installCalls++;
  std::wstring s = psz; int form = s.rfind(L"0x", 0) == 0 ? 1 : 0; std::wstring h = form ? s.substr(2, 4) : s.substr(0, 4);
  LANGID id = (LANGID)wcstoul(h.c_str(), nullptr, 16);
  if (s.find(TIPGUIDS) == std::wstring::npos) {                 // a plain keyboard layout: "LLLL:KKKKKKKK"
    if (!(flags & 1)) return FALSE;
    DWORD k = (DWORD)wcstoul(s.substr(s.find(L':') + 1).c_str(), nullptr, 16);
    for (size_t i = 0; i < L.size(); i++) if (!L[i].ours && L[i].id == id && (L[i].klid ? L[i].klid : id) == k) { L.erase(L.begin() + i); return TRUE; }
    return FALSE;
  }
  if (flags & 1) { for (size_t i = 0; i < L.size(); i++) if (L[i].ours && L[i].id == id) { L.erase(L.begin() + i); return TRUE; } return FALSE; }
  if (!(accept == 2 || accept == form) || refuse.count(id)) return form == 0 ? TRUE : FALSE;   // lies TRUE sometimes
  for (auto &e : L) if (e.ours && e.id == id) { e.ghost = false; return TRUE; }
  L.push_back({id, true}); return TRUE;
}
static UINT WINAPI fEnum(LPCWSTR, LPCWSTR, LPCWSTR, LAYOUTORTIPPROFILE *p, UINT len) {
  if (!p) return (UINT)L.size();
  UINT cap = bytesMode ? len / sizeof(LAYOUTORTIPPROFILE) : len; UINT n = 0;
  for (auto &e : L) { if (n >= cap) break; LAYOUTORTIPPROFILE &q = p[n++]; memset(&q, 0, sizeof q); q.langid = e.id;
    if (e.ours) { q.dwProfileType = 1; q.clsid = CLSID_RLI; q.guidProfile = PROFILE_RLI; swprintf(q.szId, MAX_PATH, L"%04X:%ls", e.id, TIPGUIDS); }
    else { q.dwProfileType = 2; swprintf(q.szId, MAX_PATH, L"%04X:%08X", e.id, e.klid ? e.klid : e.id); } }
  return n;
}
bool fake_person_list_has(const wchar_t *id) {
  for (auto &e : L) { if (e.ghost) continue; wchar_t b[160];
    if (e.ours) swprintf(b, 160, L"%04X:%ls", e.id, TIPGUIDS); else swprintf(b, 160, L"%04X:%08X", e.id, e.klid ? e.klid : e.id);
    if (!wcscasecmp(b, id)) return true; }
  return false;
}
HMODULE LoadLibraryW(LPCWSTR) { return (HMODULE)1; }
FARPROC GetProcAddress(HMODULE, const char *n) { return !strcmp(n, "InstallLayoutOrTip") ? (FARPROC)fInstall : (FARPROC)fEnum; }
static std::wstring show() { std::wstring s; for (auto &e : L) { wchar_t b[32]; if (e.klid) swprintf(b, 32, L"%04X:%04X ", e.id, (unsigned)e.klid); else swprintf(b, 32, L"%04X%ls ", e.id, e.ours ? (e.ghost ? L"?" : L"*") : L""); s += b; } return s; }
static int fails = 0;
static void run(const char *name, std::vector<Entry> start, int acc, std::set<LANGID> ref, std::map<std::wstring, DWORD> hkcu, std::map<std::wstring, DWORD> hklm,
                const wchar_t *args, int wantRc, std::wstring want, int wantMarker, bool bytes = true) {
  L = start; accept = acc; refuse = ref; W = World(); W.hkcu = hkcu; W.hklm = hklm; bytesMode = bytes; g_install = nullptr; g_enum = nullptr;
  wchar_t a[64]; wcscpy(a, args);
  int rc = wWinMain(nullptr, nullptr, a, 0);
  DWORD m = W.hkcu.count(keyname(KEY, L"KeyboardOwnLanguage")) ? W.hkcu[keyname(KEY, L"KeyboardOwnLanguage")] : 0;
  bool ok = rc == wantRc && show() == want && (int)m == wantMarker;
  if (!ok) fails++;
  printf("%s %-34s rc=%d list=[%ls] marker=%u%s\n", ok ? "PASS" : "FAIL", name, rc, show().c_str(), m, ok ? "" : "  <-- want different");
  if (!ok) for (auto &l : W.log) printf("      %ls\n", l.c_str());
}
int main() {
  Entry US{0x0409, false}, UR{0x0420, false};
  std::wstring rk = std::wstring(UPROF) + L"\\rhg-Rohg";
  std::map<std::wstring, DWORD> none, rhgP = {{keyname(rk.c_str(), L"TransientLangId"), 0x2400}}, done = {{keyname(KEY, L"KeyboardOwnLanguage"), 1}},
      old = {{keyname(KEY, L"KeyboardOnEnglish"), 1}}, lid = {{keyname(KEY, L"LangId"), 0x2000}};
  Entry OURS_EN{0x0409, true}, OURS_2000{0x2000, true};
  // The keyboard on its own entry (own language number); English stays first and untouched.
  run("clean, plain form -> own entry", {US}, 0, {}, none, lid, L"--setup", 0, L"0409 2000* ", 1);
  run("clean, only 0x form accepted", {US}, 1, {}, none, lid, L"--setup", 0, L"0409 2000* ", 1);
  run("clean, items-mode buffer", {US, UR}, 2, {}, none, lid, L"--setup", 0, L"0409 0420 2000* ", 1, false);
  run("clean, no HKLM number -> 2000", {US}, 2, {}, none, none, L"--setup", 0, L"0409 2000* ", 1);
  run("person has Rohingya -> its number", {US}, 2, {}, rhgP, lid, L"--setup", 0, L"0409 2400* ", 1);
  run("already on its own entry", {US, OURS_2000}, 2, {}, none, lid, L"--setup", 0, L"0409 2000* ", 1);
  run("upgrade 2.0.13: off English", {US, OURS_EN}, 2, {}, old, lid, L"--setup", 0, L"0409 2000* ", 1);
  run("upgrade at sign-in (old marker)", {US, OURS_EN}, 2, {}, old, lid, L"", 0, L"0409 2000* ", 1);
  run("both entries -> English one gone", {US, OURS_EN, OURS_2000}, 2, {}, none, lid, L"", 0, L"0409 2000* ", 1);
  run("2000 refused, rhg 2400 taken", {US}, 2, {0x2000}, rhgP, lid, L"--setup", 0, L"0409 2400* ", 1);
  run("own refused, English kept", {US, OURS_EN}, 2, {0x2000, 0x2400}, old, lid, L"--setup", 0, L"0409 0409* ", 1);
  run("own refused, nothing -> English", {US}, 2, {0x2000}, none, lid, L"--setup", 0, L"0409 0409* ", 1);
  run("everything refused -> rc 1, retry", {US}, 2, {0x0409, 0x2000, 0x2400, 0x2800, 0x2C00}, none, lid, L"--setup", 1, L"0409 ", 0);
  run("sign-in, marker set, in list -> nothing", {US, OURS_2000}, 2, {}, done, lid, L"", 0, L"0409 2000* ", 1);
  run("sign-in, marker set, dropped -> added", {US}, 2, {}, done, lid, L"", 0, L"0409 2000* ", 1);
  run("sign-in, no marker -> added", {US}, 2, {}, none, lid, L"", 0, L"0409 2000* ", 1);
  run("--setup ignores marker", {US}, 2, {}, done, lid, L"--setup", 0, L"0409 2000* ", 1);
  run("remove", {US, OURS_EN, OURS_2000}, 2, {}, done, lid, L"--remove", 0, L"0409 ", 0);
  // ---- Windows' plain US keyboard on our own entry (2000:00000409) is taken off; English's own is never touched ----
  Entry US2000{0x2000, false, 0x0409};
  Entry GHOST2000{0x2000, true, 0, true};
  run("his PC 22 Dec: ours only on by default, plain US listed, setup", {US, GHOST2000, US2000}, 2, {}, none, lid, L"--setup", 0, L"0409 2000* ", 1);
  run("his PC 22 Dec: same, marker set, sign-in", {US, GHOST2000, US2000}, 2, {}, done, lid, L"", 0, L"0409 2000* ", 1);
  run("ours only on by default, nothing else, setup", {US, GHOST2000}, 2, {}, none, lid, L"--setup", 0, L"0409 2000* ", 1);
  run("remove, plain US left on our entry", {US, OURS_2000, US2000}, 2, {}, done, lid, L"--remove", 0, L"0409 ", 0);
  run("plain US on our entry, setup", {US, OURS_2000, US2000}, 2, {}, none, lid, L"--setup", 0, L"0409 2000* ", 1);
  run("plain US on our entry, sign-in", {US, OURS_2000, US2000}, 2, {}, done, lid, L"", 0, L"0409 2000* ", 1);
  run("plain US added with ours", {US, US2000}, 2, {}, none, lid, L"--setup", 0, L"0409 2000* ", 1);
  run("dropped, only plain US left (his PC)", {US, US2000}, 2, {}, done, lid, L"", 0, L"0409 2000* ", 1);
  run("English fallback keeps US", {US}, 2, {0x2000}, none, lid, L"--setup", 0, L"0409 0409* ", 1);
  // ---- Ctrl+Shift: the "switch keyboard layout" shortcut is set to none while the keyboard sits under English ----
  const std::wstring LH = keyname(L"Keyboard Layout\\Toggle", L"Layout Hotkey"), SAVED = keyname(KEY, L"LayoutHotkeyBefore");
  auto hk = [&](const char *name, std::vector<Entry> start, std::map<std::wstring, DWORD> hkcu, std::map<std::wstring, std::wstring> sz, const wchar_t *args,
                const wchar_t *wantLayout, const wchar_t *wantSaved, int wantToggle, std::set<LANGID> ref = {}) {
    L = start; accept = 2; refuse = ref; W = World(); W.hkcu = hkcu; W.sz = sz; bytesMode = true; g_install = nullptr; g_enum = nullptr;
    wchar_t a[64]; wcscpy(a, args); wWinMain(nullptr, nullptr, a, 0);
    std::wstring lay = W.sz.count(LH) ? W.sz[LH] : L"(missing)", sav = W.sz.count(SAVED) ? W.sz[SAVED] : L"(missing)";
    bool ok = lay == wantLayout && sav == wantSaved && W.langToggle == wantToggle;
    if (!ok) fails++;
    printf("%s %-34s layout=%ls saved=%ls applied=%d%s\n", ok ? "PASS" : "FAIL", name, lay.c_str(), sav.c_str(), W.langToggle, ok ? "" : "  <-- want different");
  };
  std::map<std::wstring, std::wstring> sz0, ctrlShift = {{LH, L"2"}}, altShift = {{LH, L"1"}};
  // On its own entry the shortcut is left alone; the one changed by 2.0.10-2.0.13 comes back on upgrade.
  hk("own entry: Windows default kept", {US}, lid, sz0, L"--setup", L"(missing)", L"(missing)", 0);
  hk("own entry: Ctrl+Shift kept", {US}, lid, ctrlShift, L"--setup", L"2", L"(missing)", 0);
  hk("upgrade: Ctrl+Shift given back", {US, OURS_EN}, old, {{LH, L"3"}, {SAVED, L"2"}}, L"", L"2", L"(missing)", 1);
  hk("upgrade: default given back", {US, OURS_EN}, old, {{LH, L"3"}, {SAVED, L""}}, L"--setup", L"(missing)", L"(missing)", 1);
  hk("upgrade: person's own choice kept", {US, OURS_EN}, old, {{LH, L"1"}, {SAVED, L"2"}}, L"", L"1", L"(missing)", 0);
  // Fallback under English: Ctrl+Shift is freed as in 2.0.10.
  hk("fallback English: default freed", {US}, lid, sz0, L"--setup", L"3", L"", 1, {0x2000});
  hk("fallback English: Ctrl+Shift freed", {US}, lid, ctrlShift, L"--setup", L"3", L"2", 1, {0x2000});
  hk("fallback English: Alt+Shift kept", {US}, lid, altShift, L"--setup", L"1", L"(missing)", 0, {0x2000});
  hk("remove -> Ctrl+Shift back", {US, OURS_EN}, done, {{LH, L"3"}, {SAVED, L"2"}}, L"--remove", L"2", L"(missing)", 1);
  hk("remove, never changed", {US, OURS_2000}, done, altShift, L"--remove", L"1", L"(missing)", 0);
  // The font: Windows' copy is checked against the keyboard's own at every run and put right or loaded for the session.
  const std::wstring OWN = L"C:\\Program Files\\RLI\\fonts\\RLISans-Regular.ttf", SYS = L"C:\\Windows\\Fonts\\RLISans-Regular.ttf";
  const std::wstring FONTREG = keyname(L"Software\\Microsoft\\Windows NT\\CurrentVersion\\Fonts", L"RLI Sans (TrueType)");
  auto font = [&](const char *name, bool admin, const char *sysBytes, bool listed, bool locked, const wchar_t *args,
                  const char *wantSys, bool wantListed, std::vector<std::wstring> wantLoaded, int wantTold) {
    L = {US}; accept = 2; refuse = {}; W = World(); W.hklm = lid; bytesMode = true; g_install = nullptr; g_enum = nullptr;
    W.admin = admin; W.fontLocked = locked; W.files[OWN] = "font 1.002";
    if (sysBytes) W.files[SYS] = sysBytes;
    if (listed) W.sz[FONTREG] = L"RLISans-Regular.ttf";
    wchar_t a[64]; wcscpy(a, args);
    wWinMain(nullptr, nullptr, a, 0);
    std::string sys = W.files.count(SYS) ? W.files[SYS] : "(none)";
    bool ok = sys == wantSys && (W.sz.count(FONTREG) != 0) == wantListed && W.loaded == wantLoaded && W.fontChange == wantTold;
    if (!ok) fails++;
    printf("%s %-44s Fonts copy=%s listed=%d loaded=%zu told=%d%s\n", ok ? "PASS" : "FAIL", name, sys.c_str(), (int)W.sz.count(FONTREG), W.loaded.size(), W.fontChange, ok ? "" : "  <-- want different");
    if (!ok) for (auto &l : W.log) printf("      %ls\n", l.c_str());
  };
  font("font: installed and current -> untouched", false, "font 1.002", true, false, L"", "font 1.002", true, {}, 0);
  font("font: missing, Setup -> installed", true, nullptr, false, false, L"--setup", "font 1.002", true, {SYS}, 1);
  font("font: older copy, Setup -> replaced", true, "font 1.000", true, false, L"--setup", "font 1.002", true, {SYS}, 1);
  font("font: file there, not listed, Setup -> listed", true, "font 1.002", false, false, L"--setup", "font 1.002", true, {SYS}, 1);
  font("font: held open, Setup -> session copy", true, "font 1.000", true, true, L"--setup", "font 1.000", true, {OWN}, 1);
  font("font: missing, sign-in -> session copy", false, nullptr, false, false, L"", "(none)", false, {OWN}, 1);
  font("font: older copy, sign-in -> session copy", false, "font 1.000", true, false, L"", "font 1.000", true, {OWN}, 1);
  font("font: remove -> nothing loaded", true, "font 1.002", true, false, L"--remove", "font 1.002", true, {}, 0);
  printf("%s: %d failed\n", fails ? "FAILED" : "ALL PASS", fails);
  return fails;
}
