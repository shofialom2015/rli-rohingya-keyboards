// Tests for pending.h: run with  g++ -std=c++17 -I../.. -o /tmp/pending test.cpp && /tmp/pending
#include "pending.h"
#include <cstdio>
using namespace pending;
static int fails = 0, runs = 0;
static void check(bool ok, const char *what) { runs++; if (!ok) { fails++; printf("FAIL: %s\n", what); } }
static std::vector<wchar_t> raw(std::vector<std::wstring> v) { return join(v); }
int main() {
  const std::wstring D = L"C:\\Program Files\\Rohingya Language Institute\\RLI Rohingya Phonetic";
  const std::wstring P = L"\\??\\" + D;
  // The case found on the real PC: uninstall left the 64-bit file and the folder on the list.
  std::vector<std::wstring> real = {P + L"\\RLIRohingyaPhonetic-x86_64.dll", L"", P + L"\\RLIRohingyaPhonetic-x86_64.dll.old1", L"",
                                    L"\\??\\C:\\Windows\\Temp\\other.tmp", L"", P, L""};
  auto data = raw(real);
  auto items = split(data.data(), data.size());
  check(items.size() == 8, "split keeps empty targets");
  int removed = 0; auto out = keep_installed(items, D, removed);
  check(removed == 2, "takes off the file and the folder");
  check(out.size() == 4 && out[0] == P + L"\\RLIRohingyaPhonetic-x86_64.dll.old1" && out[2] == L"\\??\\C:\\Windows\\Temp\\other.tmp", "keeps the moved-aside copy and other programs' entries");
  // Rename entries are never touched, even for our own names.
  std::vector<std::wstring> ren = {P + L"\\RLIRohingyaPhonetic-i686.dll", L"!\\??\\C:\\x.dll"};
  out = keep_installed(ren, D, removed); check(removed == 0 && out == ren, "rename entry kept");
  // Case and trailing backslash do not matter; files in a subfolder or a folder with a similar name are not ours.
  std::vector<std::wstring> c = {L"\\??\\c:\\program files\\rohingya language institute\\rli rohingya phonetic\\", L"",
                                 P + L" 2\\RLIRohingyaPhonetic-x86_64.dll", L"", P + L"\\sub\\a.dll", L""};
  out = keep_installed(c, D + L"\\", removed);
  check(removed == 1 && out.size() == 4, "case, trailing backslash, similar folder, subfolder");
  // An empty list and a list holding only our entries.
  check(split(nullptr, 0).empty(), "empty data");
  std::vector<std::wstring> only = {P + L"\\RLIRohingyaPhoneticSettings.exe", L""};
  out = keep_installed(only, D, removed); check(removed == 1 && out.empty(), "only ours");
  // Round trip: join then split gives the same list.
  auto rt = split(raw(out.empty() ? real : out).data(), raw(out.empty() ? real : out).size());
  check(rt == real, "round trip");
  // Windows 11 form, found on the real PC: a flag number before the path.
  std::vector<std::wstring> w11 = {L"*1" + P + L"\\RLIRohingyaPhonetic-x86_64.dll", L"", L"*2" + P, L"", L"*1" + P + L"\\RLIRohingyaPhonetic-x86_64.dll.old1", L""};
  out = keep_installed(w11, D, removed);
  check(removed == 2 && out.size() == 2 && out[0] == w11[4], "Windows 11 *1/*2 form");
  // An empty folder name never matches anything.
  out = keep_installed(real, L"", removed); check(removed == 0, "empty folder");
  printf("%d/%d passed\n", runs - fails, runs);
  return fails ? 1 : 0;
}
