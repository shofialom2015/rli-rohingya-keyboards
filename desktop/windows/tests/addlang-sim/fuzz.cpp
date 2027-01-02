#include <algorithm>
// Repeated random runs of the language helper against the simulated Windows language list, plus the upgrade
// paths from every version released on 22 Dec 2026. Usage: fuzz <seed> <runs>
#define main named_cases
#include "test.cpp"
#undef main
#include <random>

static const std::wstring LH = keyname(L"Keyboard Layout\\Toggle", L"Layout Hotkey"), SAVED = keyname(KEY, L"LayoutHotkeyBefore");
static const std::wstring OWN = keyname(KEY, L"KeyboardOwnLanguage"), OLD = keyname(KEY, L"KeyboardOnEnglish");
static const std::wstring RHG = keyname((std::wstring(UPROF) + L"\\rhg-Rohg").c_str(), L"TransientLangId");
static int ffails = 0, checks = 0;
static bool expect(bool c, const char *what, unsigned run) {
  checks++;
  if (!c) { ffails++; printf("FAIL run %u: %s  list=[%ls]\n", run, what, show().c_str()); for (auto &l : W.log) printf("      %ls\n", l.c_str()); }
  return c;
}
static int call(const wchar_t *args) { wchar_t a[64]; wcscpy(a, args); g_install = nullptr; g_enum = nullptr; W.log.clear(); return wWinMain(nullptr, nullptr, a, 0); }
// Only what is really in the person's list counts; a keyboard that is only switched on by default (ghost) does not.
static bool ours_on(LANGID id) { for (auto &e : L) if (e.ours && !e.ghost && e.id == id) return true; return false; }
static bool ours_own() { for (auto &e : L) if (e.ours && !e.ghost && e.id != 0x0409) return true; return false; }
static int ours_count() { int n = 0; for (auto &e : L) n += e.ours && !e.ghost; return n; }
static std::vector<LANGID> others() { std::vector<LANGID> v; for (auto &e : L) if (!e.ours && !e.klid) v.push_back(e.id); return v; }
// A plain keyboard Windows put on a lent language number (klid set) must not stay beside our keyboard on that number.
static bool plain_beside_ours() { for (auto &e : L) if (e.klid && ours_on(e.id)) return true; return false; }
static std::wstring show_no_plain() { std::wstring s; for (auto &e : L) if (!e.klid) { wchar_t b[32]; swprintf(b, 32, L"%04X%ls ", e.id, e.ours ? L"*" : L""); s += b; } return s; }
static std::wstring sz(const std::wstring &k) { return W.sz.count(k) ? W.sz[k] : L"(missing)"; }

// One upgrade from the state a released version leaves behind, then sign-in, setup again, and remove.
static void upgrade(const char *ver, bool hotkeyChanged, const wchar_t *personsShortcut) {
  L = {{0x0409, false}, {0x0420, false}, {0x0409, true}}; accept = 2; refuse = {}; bytesMode = true; W = World();
  W.hkcu[OLD] = 1; W.hklm[keyname(KEY, L"LangId")] = 0x2000;      // Setup 2.0.14 writes LangId 0x2000 before the helper runs
  std::wstring before = personsShortcut ? personsShortcut : L"";
  if (personsShortcut) W.sz[LH] = personsShortcut;
  if (hotkeyChanged) { W.sz[SAVED] = before; W.sz[LH] = L"3"; }
  int rc = call(L"--setup");
  unsigned r = 0;
  bool ok = expect(rc == 0, "rc 0", r) & expect(show() == L"0409 0420 2000* ", "own entry, English first, Urdu kept", r)
          & expect(W.hkcu.count(OWN) && W.hkcu[OWN] == 1 && !W.hkcu.count(OLD), "markers", r)
          & expect(sz(LH) == (personsShortcut ? before : L"(missing)") && !W.sz.count(SAVED), "shortcut as before 2.0.10", r);
  std::wstring after = show();
  ok &= expect(call(L"") == 0 && show() == after, "sign-in afterwards changes nothing", r);
  ok &= expect(call(L"--setup") == 0 && show() == after && sz(LH) == (personsShortcut ? before : L"(missing)"), "Setup again changes nothing", r);
  ok &= expect(call(L"--remove") == 0 && ours_count() == 0 && others() == std::vector<LANGID>{0x0409, 0x0420} && !W.hkcu.count(OWN), "remove", r);
  printf("%s upgrade from %-6s shortcut %-9ls -> [%ls]\n", ok ? "PASS" : "FAIL", ver, personsShortcut ? personsShortcut : L"default", after.c_str());
}

int main(int argc, char **argv) {
  int named = named_cases();
  unsigned seed = argc > 1 ? (unsigned)strtoul(argv[1], nullptr, 10) : 1, runs = argc > 2 ? (unsigned)strtoul(argv[2], nullptr, 10) : 10000;
  // Upgrade paths. 2.0.9 never changed the shortcut; 2.0.10 to 2.0.13 set it to none when it was Ctrl+Shift.
  upgrade("2.0.9", false, nullptr);  upgrade("2.0.9", false, L"1");
  for (const char *v : {"2.0.10", "2.0.11", "2.0.12", "2.0.13"}) { upgrade(v, true, nullptr); upgrade(v, true, L"2"); }
  int upgradeFails = ffails;

  std::mt19937 rng(seed);
  auto pick = [&](int n) { return (int)(rng() % n); };
  const LANGID nums[] = {0x2000, 0x2400, 0x2800, 0x2C00};
  unsigned ownCases = 0, englishFallback = 0, refusedAll = 0, skipped = 0;
  for (unsigned r = 1; r <= runs; r++) {
    // A random starting PC.
    L = {{0x0409, false}}; if (pick(2)) L.push_back({0x0420, false}); if (pick(3) == 0) L.push_back({0x0401, false});
    if (pick(2)) L.push_back({0x0409, true});                        // 2.0.4-2.0.13 left it under English
    if (pick(4) == 0) L.push_back({nums[pick(4)], true});            // a leftover own entry
    if (pick(3) == 0) { LANGID g = nums[pick(4)]; bool there = false; for (auto &e : L) if (e.ours && e.id == g) there = true;
      if (!there) L.push_back({g, true, 0, true}); }                 // only switched on by default, not in the person's list
    if (pick(3) == 0) L.push_back({nums[pick(4)], false, 0x0409});   // Windows' plain US keyboard on a lent number
    accept = pick(3); bytesMode = pick(4) != 0; refuse.clear();
    for (LANGID id : {0x0409, 0x2000, 0x2400, 0x2800, 0x2C00}) if (pick(5) == 0) refuse.insert(id);
    W = World();
    LANGID rhg = pick(3) == 0 ? nums[pick(4)] : 0; if (rhg) W.hkcu[RHG] = rhg;
    LANGID lid = pick(4) ? 0x2000 : (pick(2) ? nums[pick(4)] : 0); if (lid) W.hklm[keyname(KEY, L"LangId")] = lid;
    if (pick(2)) W.hkcu[OLD] = 1;
    bool ownMarker = pick(5) == 0; if (ownMarker) W.hkcu[OWN] = 1;
    const wchar_t *shortcuts[] = {nullptr, L"1", L"2", L"3"}; const wchar_t *sc = shortcuts[pick(4)]; if (sc) W.sz[LH] = sc;
    bool hadSaved = pick(3) == 0; std::wstring savedVal = pick(2) ? L"2" : L"";
    if (hadSaved) { W.sz[SAVED] = savedVal; W.sz[LH] = L"3"; }
    const wchar_t *args = pick(2) ? L"--setup" : L"";
    std::vector<LANGID> othersBefore = others(); std::wstring listBefore = show(); std::wstring show_no_plain_before = show_no_plain();
    bool hadOwn = ours_own(), hadAny = ours_count() > 0;
    // Which own numbers Windows would accept in a form the helper tries (both forms are tried).
    bool ownPossible = false;
    for (LANGID id : {rhg, lid, (LANGID)0x2000}) if (id && id != 0x0409 && !refuse.count(id)) ownPossible = true;
    bool englishPossible = !refuse.count(0x0409);

    int rc = call(args);
    if (ownMarker && wcscmp(args, L"--setup") != 0 && hadAny) {      // set up and still in the list: sign-in only tidies
      skipped++;
      expect(rc == 0 && show_no_plain() == show_no_plain_before && !plain_beside_ours(), "set-up person: only a plain keyboard beside ours is taken off", r);
      continue;
    }
    expect(others() == othersBefore, "other keyboards and their order untouched (English stays first)", r);
    if (hadOwn || ownPossible) {
      ownCases++;
      expect(rc == 0 && ours_own() && !ours_on(0x0409), "own entry, not under English", r);
      expect(!plain_beside_ours(), "no plain keyboard left beside ours", r);
      expect(W.hkcu.count(OWN) && !W.hkcu.count(OLD), "markers after own entry", r);
      if (hadSaved) expect(!W.sz.count(SAVED) && sz(LH) == (savedVal.empty() ? L"(missing)" : savedVal), "shortcut given back", r);
      else expect(sz(LH) == (sc ? sc : L"(missing)"), "shortcut not touched", r);
    } else if (hadAny || englishPossible) {
      englishFallback++;
      expect(rc == 0 && ours_on(0x0409) && !ours_own(), "fallback: under English", r);
      bool wasCtrlShift = hadSaved || !sc || wcscmp(sc, L"2") == 0;
      expect(wasCtrlShift ? sz(LH) == L"3" : sz(LH) == sc, "fallback: Ctrl+Shift freed only if it was Ctrl+Shift", r);
    } else {
      refusedAll++;
      expect(rc == 1 && ours_count() == 0 && !W.hkcu.count(OWN), "everything refused: rc 1, tried again at next sign-in", r);
    }
    if (rc != 0) continue;
    std::wstring after = show(); std::wstring layoutAfter = sz(LH);
    expect(call(L"") == 0 && show() == after && sz(LH) == layoutAfter, "next sign-in changes nothing", r);
    expect(call(L"--setup") == 0 && show() == after && sz(LH) == layoutAfter, "Setup again changes nothing", r);
    std::vector<LANGID> oursBeforeRemove; for (auto &e : L) if (e.ours && !e.ghost && e.id != 0x0409) oursBeforeRemove.push_back(e.id);
    std::vector<LANGID> plainElsewhere; for (auto &e : L) if (e.klid && std::find(oursBeforeRemove.begin(), oursBeforeRemove.end(), e.id) == oursBeforeRemove.end()) plainElsewhere.push_back(e.id);
    call(L"--remove");
    expect(ours_count() == 0 && others() == othersBefore && !W.hkcu.count(OWN) && !W.hkcu.count(OLD) && !W.sz.count(SAVED), "remove: keyboard, markers and saved shortcut gone", r);
    { bool ok = true; for (auto &e : L) if (e.klid) { bool was = std::find(plainElsewhere.begin(), plainElsewhere.end(), e.id) != plainElsewhere.end(); if (!was) ok = false; }
      expect(ok, "remove: no plain keyboard left where ours was; other plain keyboards kept", r);
      size_t kept = 0; for (auto &e : L) if (e.klid) kept++; expect(kept == plainElsewhere.size(), "remove: plain keyboards elsewhere untouched", r); }
  }
  printf("seed %u: %u random runs, %d checks, %d failed (own entry %u, English fallback %u, all refused %u, already set up %u); upgrades %d failed; named cases %d failed\n",
         seed, runs, checks, ffails - upgradeFails, ownCases, englishFallback, refusedAll, skipped, upgradeFails, named);
  return ffails || named;
}
