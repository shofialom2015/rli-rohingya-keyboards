// Rohingya Phonetic Keyboard: plain-text checks the keyboard makes on text it reads from Microsoft Word. Kept apart from
// Word's object model so they can be tested on their own (tests/wordtext).
// Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute.
#pragma once
#include <string>
#include <utility>
#include <vector>
#include <cwctype>

namespace wordtext {

// A Rohingya Script character (U+10D00 to U+10D3F) starts at t[i] (two UTF-16 units).
inline bool is_rohingya_at(const std::wstring &t, size_t i) {
  return i + 1 < t.size() && t[i] == 0xD803 && t[i + 1] >= 0xDD00 && t[i + 1] <= 0xDD3F;
}
// A Rohingya tone mark (U+10D24 to U+10D27) starts at t[i].
inline bool is_tone_mark_at(const std::wstring &t, size_t i) {
  return i + 1 < t.size() && t[i] == 0xD803 && t[i + 1] >= 0xDD24 && t[i + 1] <= 0xDD27;
}
// How many tone marks the text ends with.
inline int trailing_tone_marks(const std::wstring &t) {
  int n = 0;
  for (size_t i = t.size(); i >= 2 && is_tone_mark_at(t, i - 2); i -= 2) n++;
  return n;
}
// Height of a stack of `count` tone marks starting at t[first], above the baseline, in thousandths of the text size,
// measured in RLI Sans 1.002 (tests/wordtext): how high the top mark reaches when it sits on the tallest letter, plus
// the height of every mark under it. Below the baseline the font needs 293.
inline int stack_top(const std::wstring &t, size_t first, int count) {
  static const int reach[4] = {1199, 1209, 1170, 1159};   // U+10D24, U+10D25, U+10D26, U+10D27 on a letter
  static const int lift[4] = {375, 365, 289, 305};        // the same marks under another mark
  int top = reach[t[first + 2 * (count - 1) + 1] - 0xDD24];
  for (int k = 0; k + 1 < count; k++) top += lift[t[first + 2 * k + 1] - 0xDD24];
  return top;
}
// Rohingya text with no letters of a left-to-right script in it (an English word keeps the line left-to-right).
inline bool rohingya_only(const std::wstring &t) {
  bool rohingya = false;
  for (size_t i = 0; i < t.size(); i++) {
    if (is_rohingya_at(t, i)) { rohingya = true; i++; continue; }
    if (iswalpha(t[i])) return false;
  }
  return rohingya;
}
// Word's XML for a range (Range.WordOpenXML): true if a run of text holding Rohingya lacks the right-to-left mark
// (<w:rtl/>, or <w:rtl w:val="0"/> / "false"), so Word would order it like English.
inline bool xml_lacks_rtl_mark(const std::wstring &xml) {
  size_t at = xml.find(L"<w:body>");
  while (at != std::wstring::npos && (at = xml.find(L"<w:r", at)) != std::wstring::npos) {   // each run of text
    if (at + 4 >= xml.size() || (xml[at + 4] != L'>' && xml[at + 4] != L' ')) { at += 4; continue; }   // not <w:rPr> ...
    size_t end = xml.find(L"</w:r>", at);
    if (end == std::wstring::npos) break;
    const std::wstring run = xml.substr(at, end - at);
    bool rohingya = false;
    for (size_t i = 0; i < run.size() && !rohingya; i++) rohingya = is_rohingya_at(run, i);
    if (rohingya) {
      size_t mark = run.find(L"<w:rtl");
      if (mark == std::wstring::npos) return true;
      size_t close = run.find(L'>', mark);
      const std::wstring tag = run.substr(mark, close == std::wstring::npos ? 0 : close - mark);
      if (tag.find(L"w:val=\"0\"") != std::wstring::npos || tag.find(L"w:val=\"false\"") != std::wstring::npos) return true;
    }
    at = end;
  }
  return false;
}

// Text with no letters of any script (punctuation, digits, spaces): Word gives it a direction only from the run's
// right-to-left mark, so the keyboard checks that mark after such a key.
inline bool has_no_letters(const std::wstring &t) {
  if (t.empty()) return false;
  for (size_t i = 0; i < t.size(); i++) {
    if (is_rohingya_at(t, i)) {
      if (t[i + 1] < 0xDD30) return false;        // a Rohingya letter or mark; U+10D30 to U+10D39 are digits
      i++; continue;
    }
    if (iswalpha(t[i])) return false;
  }
  return true;
}
// Word's XML for a range: true if any run of text in its body lacks the right-to-left mark.
inline bool xml_any_run_lacks_rtl(const std::wstring &xml) {
  size_t at = xml.find(L"<w:body>");
  while (at != std::wstring::npos && (at = xml.find(L"<w:r", at)) != std::wstring::npos) {
    if (at + 4 >= xml.size() || (xml[at + 4] != L'>' && xml[at + 4] != L' ')) { at += 4; continue; }
    size_t end = xml.find(L"</w:r>", at);
    if (end == std::wstring::npos) break;
    const std::wstring run = xml.substr(at, end - at);
    if (run.find(L"<w:t") != std::wstring::npos) {
      size_t mark = run.find(L"<w:rtl");
      if (mark == std::wstring::npos) return true;
      size_t close = run.find(L'>', mark);
      const std::wstring tag = run.substr(mark, close == std::wstring::npos ? 0 : close - mark);
      if (tag.find(L"w:val=\"0\"") != std::wstring::npos || tag.find(L"w:val=\"false\"") != std::wstring::npos) return true;
    }
    at = end;
  }
  return false;
}

// The stretches of a paragraph's text that Word must treat as right-to-left text: [first, second) positions.
// A stretch runs from one Rohingya character to the last one that follows with only spaces, signs and digits between
// them, so a comma, colon or number between two Rohingya words belongs to it. In a right-to-left paragraph the signs
// and spaces on either side of the stretch belong to it too (a bracket before the first word, a full stop after the
// last); a digit or a letter of another script ends it, and so does a line end, a table cell end or a field.
// Word marks all of these the same way when an Arabic-script keyboard types them.
inline std::vector<std::pair<size_t, size_t>> rtl_stretches(const std::wstring &t, bool rtl_paragraph) {
  auto breaks = [&](size_t i) {   // nothing right-to-left passes this character
    return t[i] < 0x20 || t[i] == 0x2028 || t[i] == 0x2029 || t[i] == 0xFFFC || (!is_rohingya_at(t, i) && iswalpha(t[i]));
  };
  std::vector<std::pair<size_t, size_t>> out;
  for (size_t i = 0; i < t.size();) {
    if (!is_rohingya_at(t, i)) { i++; continue; }
    size_t first = i, last = i + 2;   // `last`: just after the last Rohingya character of the stretch
    for (size_t j = last; j < t.size() && !breaks(j);) {
      if (is_rohingya_at(t, j)) { j += 2; last = j; } else j++;
    }
    if (rtl_paragraph) {
      size_t floor = out.empty() ? 0 : out.back().second;
      const size_t core_first = first, core_last = last;
      while (first > floor && !breaks(first - 1)) first--;
      while (last < t.size() && !breaks(last)) last++;
      // Digits written onto a word of another script ("Word2", "3rd") stay with that word.
      if (first > floor && iswalpha(t[first - 1])) while (first < core_first && iswdigit(t[first])) first++;
      if (last < t.size() && iswalpha(t[last])) while (last > core_last && iswdigit(t[last - 1])) last--;
    }
    out.emplace_back(first, last);
    i = last;
  }
  return out;
}

// Word's XML for one whole paragraph (Range.WordOpenXML): the paragraph's text as Word counts it, and for each
// character whether its run carries the right-to-left mark. Returns false when the paragraph holds something whose
// place in the text is not certain (a field, a picture, a note mark ...); the caller then decides without positions.
// The XML is always read for a whole paragraph: reading it for a few characters of a page header ends Word
// (Word 16.0.20625, found 23 Dec 2026).
inline bool xml_text_marks(const std::wstring &xml, std::wstring &text, std::vector<bool> &rtl) {
  text.clear(); rtl.clear();
  size_t at = xml.find(L"<w:body>");
  if (at == std::wstring::npos) return false;
  while ((at = xml.find(L"<w:r", at)) != std::wstring::npos) {
    if (at + 4 >= xml.size() || (xml[at + 4] != L'>' && xml[at + 4] != L' ')) { at += 4; continue; }   // not <w:rPr> ...
    size_t end = xml.find(L"</w:r>", at);
    if (end == std::wstring::npos) return false;
    std::wstring run = xml.substr(at, end - at);
    bool marked = false;
    size_t props = run.find(L"<w:rPr>"), props_end = run.find(L"</w:rPr>");
    if (props != std::wstring::npos && props_end != std::wstring::npos && props_end > props) {
      const std::wstring pr = run.substr(props, props_end - props);
      size_t mark = pr.find(L"<w:rtl");
      if (mark != std::wstring::npos) {
        size_t close = pr.find(L'>', mark);
        const std::wstring tag = pr.substr(mark, close == std::wstring::npos ? 0 : close - mark);
        marked = tag.find(L"w:val=\"0\"") == std::wstring::npos && tag.find(L"w:val=\"false\"") == std::wstring::npos;
      }
      run.erase(props, props_end + 8 - props);
    }
    for (size_t i = run.find(L'>') + 1; i < run.size();) {   // what the run holds, after its opening tag
      if (run[i] != L'<') return false;
      size_t close = run.find(L'>', i);
      if (close == std::wstring::npos) return false;
      const std::wstring tag = run.substr(i, close - i + 1);
      const bool empty = tag.size() >= 2 && tag[tag.size() - 2] == L'/';
      if (tag.compare(0, 5, L"<w:t>") == 0 || tag.compare(0, 5, L"<w:t ") == 0) {
        if (empty) { i = close + 1; continue; }
        size_t stop = run.find(L"</w:t>", close);
        if (stop == std::wstring::npos) return false;
        for (size_t k = close + 1; k < stop; k++) {
          wchar_t c = run[k];
          if (c == L'&') {
            static const struct { const wchar_t *name; wchar_t ch; } known[] = {{L"&amp;", L'&'}, {L"&lt;", L'<'}, {L"&gt;", L'>'}, {L"&quot;", L'"'}, {L"&apos;", L'\''}};
            bool found = false;
            for (const auto &e : known) {
              const size_t n = std::char_traits<wchar_t>::length(e.name);
              if (run.compare(k, n, e.name) == 0) { c = e.ch; k += n - 1; found = true; break; }
            }
            if (!found) return false;
          }
          text += c; rtl.push_back(marked);
        }
        i = stop + 6;
      } else if (tag.compare(0, 7, L"<w:tab/") == 0) { text += L'\t'; rtl.push_back(marked); i = close + 1; }
      else if (tag.compare(0, 6, L"<w:br/") == 0) { text += (wchar_t)0x0B; rtl.push_back(marked); i = close + 1; }
      else if (tag.compare(0, 26, L"<w:lastRenderedPageBreak/>") == 0) i = close + 1;
      else return false;
    }
    at = end;
  }
  return true;
}
// True if any character of [first, last) lacks the mark; positions past the end of `rtl` are not looked at.
inline bool any_unmarked(const std::vector<bool> &rtl, size_t first, size_t last) {
  for (size_t i = first; i < last && i < rtl.size(); i++) if (!rtl[i]) return true;
  return false;
}

// Word's XML for one paragraph can hold more than that paragraph: the lines of a text box anchored to it (twice),
// and, for the last line of a table cell, the cell's other lines (seen in Word 16.0.20625). This returns the body
// with text boxes taken out and only the last paragraph left, which is the paragraph asked for.
inline std::wstring xml_own_paragraph(const std::wstring &xml) {
  size_t body = xml.find(L"<w:body>");
  if (body == std::wstring::npos) return L"";
  std::wstring b = xml.substr(body + 8);
  for (size_t open; (open = b.find(L"<w:txbxContent")) != std::wstring::npos;) {
    size_t close = b.find(L"</w:txbxContent>", open);
    if (close == std::wstring::npos) { b.erase(open); break; }
    b.erase(open, close + 16 - open);
  }
  size_t last = std::wstring::npos;
  for (size_t at = 0; (at = b.find(L"<w:p", at)) != std::wstring::npos; at += 4)
    if (at + 4 < b.size() && (b[at + 4] == L'>' || b[at + 4] == L' ')) last = at;
  return L"<w:body>" + (last == std::wstring::npos ? b : b.substr(last));
}

// The paragraph of Word's XML whose text is `text` (the paragraph's text as Word gives it, its end mark included),
// looked for from the last paragraph back, with the mark of each character. Word's XML for the only line of a table
// cell ends with an empty paragraph that follows the table (Word 16.0.17932, measured 1 Jan 2027), so the last
// paragraph is not always the one asked for. False when no paragraph matches character by character.
inline bool xml_paragraph_marks(const std::wstring &xml, const std::wstring &text, std::wstring &flat, std::vector<bool> &rtl) {
  size_t body = xml.find(L"<w:body>");
  if (body == std::wstring::npos) return false;
  std::wstring b = xml.substr(body + 8);
  for (size_t open; (open = b.find(L"<w:txbxContent")) != std::wstring::npos;) {
    size_t close = b.find(L"</w:txbxContent>", open);
    if (close == std::wstring::npos) { b.erase(open); break; }
    b.erase(open, close + 16 - open);
  }
  std::vector<size_t> starts;
  for (size_t at = 0; (at = b.find(L"<w:p", at)) != std::wstring::npos; at += 4)
    if (at + 4 < b.size() && (b[at + 4] == L'>' || b[at + 4] == L' ')) starts.push_back(at);
  for (size_t k = starts.size(); k-- > 0;) {
    const size_t at = starts[k], tag_end = b.find(L'>', at);
    if (tag_end == std::wstring::npos || b[tag_end - 1] == L'/') continue;          // <w:p ... />: an empty paragraph
    const size_t end = b.find(L"</w:p>", at);
    if (end == std::wstring::npos) continue;
    if (!xml_text_marks(L"<w:body>" + b.substr(at, end + 6 - at), flat, rtl) || flat.empty()) continue;
    if (text.compare(0, flat.size(), flat) == 0 && text.find_first_not_of(L"\r\n\x07\x0B\x0C", flat.size()) == std::wstring::npos) return true;
  }
  flat.clear(); rtl.clear();
  return false;
}

// The first letter of the text is a Rohingya one (spaces, signs and digits before it do not count).
inline bool starts_with_rohingya(const std::wstring &t) {
  for (size_t i = 0; i < t.size(); i++) {
    if (is_rohingya_at(t, i)) return true;
    if (iswalpha(t[i])) return false;
  }
  return false;
}
// Plain text that can be written back whole: nothing in it but characters and paragraph ends (no picture, field,
// mention or other object, which Word shows as a control character or U+FFFC).
inline bool is_plain_text(const std::wstring &t) {
  for (wchar_t c : t)
    if ((c < 0x20 && c != L'\r' && c != L'\t') || c == 0xFFFC || c == 0xFFFE || c == 0xFFFF) return false;
  return true;
}
// A comment's text (paragraphs separated by \r) as the XML that Word's Range.InsertXML takes (the Word 2003 form,
// the smallest it accepts): a paragraph whose first letter is Rohingya is right-to-left, and every Rohingya stretch
// (see rtl_stretches) is a run marked right-to-left in `font`. Everything else is written back as it was. The
// right-to-left paragraph is also set to the right edge: the comment card draws it from the left otherwise.
inline std::wstring comment_xml(const std::wstring &text, const std::wstring &font) {
  auto esc = [](const std::wstring &t) {
    std::wstring o;
    for (wchar_t c : t) {
      if (c == L'&') o += L"&amp;"; else if (c == L'<') o += L"&lt;"; else if (c == L'>') o += L"&gt;";
      else if (c == L'"') o += L"&quot;"; else o += c;
    }
    return o;
  };
  auto runs = [&](const std::wstring &t, bool marked) {   // a stretch of text: tabs become <w:tab/>
    std::wstring o;
    const std::wstring open = marked
      ? L"<w:r><w:rPr><w:rFonts w:ascii=\"" + esc(font) + L"\" w:h-ansi=\"" + esc(font) + L"\" w:cs=\"" + esc(font) + L"\"/><w:rtl/></w:rPr>"
      : std::wstring(L"<w:r>");
    for (size_t a = 0; a < t.size();) {
      size_t b = t.find(L'\t', a);
      if (b == std::wstring::npos) b = t.size();
      if (b > a) o += open + L"<w:t>" + esc(t.substr(a, b - a)) + L"</w:t></w:r>";
      if (b < t.size()) { o += open + L"<w:tab/></w:r>"; b++; }
      a = b;
    }
    return o;
  };
  // The style table names Word's own comment style, so the paragraphs keep it (without it they become Normal).
  std::wstring out = L"<w:wordDocument xml:space=\"preserve\" xmlns:w=\"http://schemas.microsoft.com/office/word/2003/wordml\">"
                     L"<w:styles><w:style w:type=\"paragraph\" w:styleId=\"CommentText\"><w:name w:val=\"annotation text\"/></w:style></w:styles>"
                     L"<w:body>";
  for (size_t a = 0; a <= text.size();) {
    size_t b = text.find(L'\r', a);
    if (b == std::wstring::npos) b = text.size();
    if (b == text.size() && b == a && a > 0) break;        // the text ended with a paragraph end: no empty one after it
    const std::wstring para = text.substr(a, b - a);
    const bool rtl = starts_with_rohingya(para);
    out += rtl ? L"<w:p><w:pPr><w:pStyle w:val=\"CommentText\"/><w:bidi/><w:jc w:val=\"right\"/></w:pPr>" : L"<w:p><w:pPr><w:pStyle w:val=\"CommentText\"/></w:pPr>";
    size_t at = 0;
    for (const auto &st : rtl_stretches(para, rtl)) {
      if (st.first > at) out += runs(para.substr(at, st.first - at), false);
      out += runs(para.substr(st.first, st.second - st.first), true);
      at = st.second;
    }
    if (at < para.size()) out += runs(para.substr(at), false);
    out += L"</w:p>";
    a = b + 1;
  }
  return out + L"</w:body></w:wordDocument>";
}

}  // namespace wordtext
