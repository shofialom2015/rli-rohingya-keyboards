// Rohingya Phonetic Keyboard: does a font have a letter for a given character? Reads the font's own character map
// ("cmap" table, OpenType specification), so characters beyond U+FFFF such as the Rohingya Script letters
// (U+10D00 to U+10D3F) are found too; Windows' GetGlyphIndices and GetFontUnicodeRanges stop at U+FFFF.
// Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute.
#pragma once
#include <cstddef>
#include <cstdint>

namespace fontcmap {

inline uint16_t u16(const unsigned char *p) { return (uint16_t)(p[0] << 8 | p[1]); }
inline uint32_t u32(const unsigned char *p) { return (uint32_t)p[0] << 24 | (uint32_t)p[1] << 16 | (uint32_t)p[2] << 8 | p[3]; }

// cmap: the whole "cmap" table. True if the font maps cp to a glyph other than glyph 0 (the "missing letter" box).
inline bool has_char(const unsigned char *cmap, size_t size, uint32_t cp) {
  if (!cmap || size < 4) return false;
  uint16_t n = u16(cmap + 2);
  for (uint16_t i = 0; i < n; i++) {
    size_t rec = 4 + (size_t)i * 8;
    if (rec + 8 > size) return false;
    uint16_t platform = u16(cmap + rec), encoding = u16(cmap + rec + 2);
    uint32_t off = u32(cmap + rec + 4);
    if (off + 4 > size) continue;
    bool unicode = platform == 0 || (platform == 3 && (encoding == 1 || encoding == 10));
    if (!unicode) continue;
    const unsigned char *t = cmap + off;
    uint16_t format = u16(t);
    if (format == 12 || format == 13) {                       // whole Unicode range: groups of characters
      if (off + 16 > size) continue;
      uint32_t groups = u32(t + 12);
      if (groups > (size - off - 16) / 12) continue;
      for (uint32_t g = 0; g < groups; g++) {
        const unsigned char *e = t + 16 + (size_t)g * 12;
        uint32_t first = u32(e), last = u32(e + 4), glyph = u32(e + 8);
        if (cp >= first && cp <= last) return format == 12 ? glyph + (cp - first) != 0 : glyph != 0;
      }
    } else if (format == 4 && cp <= 0xFFFF) {                 // characters up to U+FFFF only
      if (off + 14 > size) continue;
      uint16_t segs = u16(t + 6) / 2;
      size_t need = 16 + (size_t)segs * 8;
      if (off + need > size) continue;
      const unsigned char *ends = t + 14, *starts = ends + segs * 2 + 2, *deltas = starts + segs * 2, *ranges = deltas + segs * 2;
      for (uint16_t s = 0; s < segs; s++) {
        uint16_t end = u16(ends + s * 2), start = u16(starts + s * 2);
        if (cp < start || cp > end) continue;
        uint16_t delta = u16(deltas + s * 2), range = u16(ranges + s * 2);
        if (!range) return (uint16_t)(cp + delta) != 0;
        size_t at = (size_t)(ranges + s * 2 - cmap) + range + (cp - start) * 2;
        if (at + 2 > size) break;
        uint16_t glyph = u16(cmap + at);
        return glyph && (uint16_t)(glyph + delta) != 0;
      }
    }
  }
  return false;
}

}  // namespace fontcmap
