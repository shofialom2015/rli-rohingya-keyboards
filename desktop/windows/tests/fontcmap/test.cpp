// Tests for fontcmap.h against real font files:
//   g++ -std=c++17 -I../.. -o /tmp/fontcmap test.cpp && /tmp/fontcmap <font with Rohingya> <font without>
#include "fontcmap.h"
#include <cstdio>
#include <cstring>
#include <vector>
static std::vector<unsigned char> cmap_of(const char *path) {
  std::vector<unsigned char> f, out;
  FILE *fp = fopen(path, "rb"); if (!fp) return out;
  unsigned char b[65536]; size_t n;
  while ((n = fread(b, 1, sizeof b, fp)) > 0) f.insert(f.end(), b, b + n);
  fclose(fp);
  if (f.size() < 12) return out;
  uint16_t tables = fontcmap::u16(&f[4]);
  for (uint16_t i = 0; i < tables; i++) {
    const unsigned char *r = &f[12 + i * 16];
    if (!memcmp(r, "cmap", 4)) { uint32_t off = fontcmap::u32(r + 8), len = fontcmap::u32(r + 12); out.assign(f.begin() + off, f.begin() + off + len); }
  }
  return out;
}
int main(int argc, char **argv) {
  if (argc < 3) return 2;
  auto yes = cmap_of(argv[1]), no = cmap_of(argv[2]);
  int fails = 0;
  auto check = [&](bool ok, const char *what) { if (!ok) { fails++; printf("FAIL: %s\n", what); } };
  check(!yes.empty() && !no.empty(), "cmap tables read");
  for (uint32_t cp : {0x10D00u, 0x10D10u, 0x10D21u, 0x10D24u, 0x10D30u}) check(fontcmap::has_char(yes.data(), yes.size(), cp), "Rohingya font has the letter");
  for (uint32_t cp : {0x10D00u, 0x10D10u, 0x10D30u}) check(!fontcmap::has_char(no.data(), no.size(), cp), "other font lacks the letter");
  check(fontcmap::has_char(no.data(), no.size(), 'A'), "other font has A (format 4)");
  check(!fontcmap::has_char(no.data(), no.size(), 0x10D3Fu + 0x100), "unassigned");
  check(!fontcmap::has_char(nullptr, 0, 0x10D10), "no table");
  std::vector<unsigned char> cut(yes.begin(), yes.begin() + yes.size() / 3);
  fontcmap::has_char(cut.data(), cut.size(), 0x10D10);        // must not read past the end (run under -fsanitize=address)
  printf(fails ? "%d failed\n" : "all passed\n", fails);
  return fails ? 1 : 0;
}
