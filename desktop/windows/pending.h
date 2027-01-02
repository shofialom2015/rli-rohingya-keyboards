// Rohingya Phonetic Keyboard: keeps Windows from deleting the keyboard's newly installed files at the next restart.
// Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute.
//
// Why (23 Dec 2026, found on a real PC): Uninstall marks files that programs still have open for removal at the next
// restart (Windows' list HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\PendingFileRenameOperations). When
// Setup is run again before that restart, the new files have the same names, so the restart would delete the
// working keyboard. Setup therefore takes off the list every "delete" entry for its own folder and for the files it
// has just installed there. Moved-aside copies (".old" in the name) stay on the list and are still removed.
//
// The value is a list of pairs: source, then target; an empty target means "delete the source". Sources are
// written as "\??\C:\..." (Windows 11: "*1\??\C:\..." or "*2\??\..."). Rename entries (non-empty target) are never touched.
#pragma once
#include <cwctype>
#include <string>
#include <vector>

namespace pending {

inline std::wstring lower(std::wstring s) { for (auto &c : s) c = (wchar_t)towlower(c); return s; }

inline std::wstring plain_path(const std::wstring &s) {
  std::wstring p = s;
  if (p.size() > 1 && p[0] == L'*') {                               // Windows 11 writes "*1\??\C:\..." (a flag number first)
    size_t i = 1;
    while (i < p.size() && iswdigit(p[i])) i++;
    p = p.substr(i);
  }
  if (p.rfind(L"\\??\\", 0) == 0) p = p.substr(4);
  while (p.size() > 3 && (p.back() == L'\\' || p.back() == L'/')) p.pop_back();
  return lower(p);
}

// True if a "delete at restart" entry would remove the folder itself or one of the files Setup has just put in it.
inline bool removes_installed(const std::wstring &source, const std::wstring &folder) {
  std::wstring dir = plain_path(folder), p = plain_path(source);
  if (dir.empty()) return false;
  if (p == dir) return true;
  if (p.size() <= dir.size() + 1 || p.compare(0, dir.size(), dir) != 0 || p[dir.size()] != L'\\') return false;
  std::wstring name = p.substr(dir.size() + 1);
  if (name.find(L'\\') != std::wstring::npos) return false;          // only files directly in the folder
  return name.find(L".old") == std::wstring::npos;                  // a moved-aside copy is still removed
}

// Splits the raw REG_MULTI_SZ data (count wide characters) into strings. Empty strings are real entries here
// (an empty target), so the data is cut only by its length, never at a double null.
inline std::vector<std::wstring> split(const wchar_t *data, size_t count) {
  std::vector<std::wstring> out;
  size_t i = 0;
  while (i < count) {
    size_t j = i;
    while (j < count && data[j]) j++;
    out.emplace_back(data + i, j - i);
    i = j + 1;
  }
  if (out.size() % 2 == 1 && out.back().empty()) out.pop_back();     // the list's closing null
  return out;
}

inline std::vector<wchar_t> join(const std::vector<std::wstring> &items) {
  std::vector<wchar_t> out;
  for (auto &s : items) { out.insert(out.end(), s.begin(), s.end()); out.push_back(0); }
  out.push_back(0);
  return out;
}

// Returns the list without the entries that would delete the installed keyboard; removed = number of pairs taken off.
inline std::vector<std::wstring> keep_installed(const std::vector<std::wstring> &items, const std::wstring &folder, int &removed) {
  std::vector<std::wstring> out;
  removed = 0;
  size_t n = items.size() - items.size() % 2;
  for (size_t i = 0; i < n; i += 2) {
    if (items[i + 1].empty() && removes_installed(items[i], folder)) { removed++; continue; }
    out.push_back(items[i]); out.push_back(items[i + 1]);
  }
  for (size_t i = n; i < items.size(); i++) out.push_back(items[i]);  // an odd leftover is kept as it was
  return out;
}

}  // namespace pending
