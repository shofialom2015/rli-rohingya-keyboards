// Tests of wordtext.h, the plain-text checks the keyboard makes on text read from Microsoft Word.
// Run: g++ -std=c++17 -I../.. -o /tmp/wordtext test.cpp && /tmp/wordtext stacks.txt
#include "wordtext.h"
#include <cstdio>
#include <fstream>
#include <sstream>
#include <vector>

using namespace wordtext;
static int fails = 0, checks = 0;
static void check(bool ok, const char *what) { checks++; if (!ok) { fails++; std::printf("FAIL %s\n", what); } }

static std::wstring utf16(std::initializer_list<unsigned> cps) {   // code points as UTF-16, as Word gives text
  std::wstring s;
  for (unsigned c : cps) {
    if (c < 0x10000) s += (wchar_t)c;
    else { c -= 0x10000; s += (wchar_t)(0xD800 + (c >> 10)); s += (wchar_t)(0xDC00 + (c & 0x3FF)); }
  }
  return s;
}

int main(int argc, char **argv) {
  // Tone marks at the end of the text.
  check(trailing_tone_marks(L"") == 0, "empty text");
  check(trailing_tone_marks(utf16({0x10D10})) == 0, "letter, no mark");
  check(trailing_tone_marks(utf16({0x10D10, 0x10D27})) == 1, "one mark");
  check(trailing_tone_marks(utf16({0x10D10, 0x10D27, 0x10D24})) == 2, "two marks");
  check(trailing_tone_marks(utf16({0x10D10, 0x10D24, 0x10D25, 0x10D26, 0x10D27})) == 4, "four marks");
  check(trailing_tone_marks(utf16({0x10D24, 0x10D10, 0x10D25})) == 1, "a letter between marks");
  check(trailing_tone_marks(utf16({0x10D10, 0x10D27, 0x20})) == 0, "space after the mark");
  check(trailing_tone_marks(utf16({0x10D10, 0x10D22, 0x10D27})) == 1, "U+10D22 is not a tone mark");
  check(trailing_tone_marks(utf16({0x10D28})) == 0, "U+10D28 is not a tone mark");
  check(trailing_tone_marks(std::wstring(1, (wchar_t)0xDD27)) == 0, "half a character");

  // Letters of a left-to-right script keep a line left-to-right.
  check(rohingya_only(utf16({0x10D13, 0x10D27, 0x10D22, 0x20, 0x10D12})), "Rohingya words");
  check(rohingya_only(utf16({0x10D13, 0x20, 0x31, 0x2E, 0x0D})), "Rohingya with a digit, full stop and line end");
  check(!rohingya_only(utf16({0x10D13, 0x20, 'W', 'o', 'r', 'd'})), "Rohingya with an English word");
  check(!rohingya_only(L"Word"), "English only");
  check(!rohingya_only(L"\r"), "empty line");

  // Word's right-to-left mark on runs of Rohingya text.
  const std::wstring ro = utf16({0x10D10, 0x10D21});
  auto doc = [](const std::wstring &body) { return L"<pkg><w:body>" + body + L"</w:body></pkg>"; };
  check(!xml_lacks_rtl_mark(doc(L"<w:p><w:r><w:rPr><w:rtl/></w:rPr><w:t>" + ro + L"</w:t></w:r></w:p>")), "marked run");
  check(xml_lacks_rtl_mark(doc(L"<w:p><w:r><w:t>" + ro + L"</w:t></w:r></w:p>")), "unmarked run");
  check(xml_lacks_rtl_mark(doc(L"<w:p><w:r w:rsidR=\"00A1\"><w:rPr><w:rtl w:val=\"0\"/></w:rPr><w:t>" + ro + L"</w:t></w:r></w:p>")), "mark turned off (0)");
  check(xml_lacks_rtl_mark(doc(L"<w:p><w:r><w:rPr><w:rtl w:val=\"false\"/></w:rPr><w:t>" + ro + L"</w:t></w:r></w:p>")), "mark turned off (false)");
  check(!xml_lacks_rtl_mark(doc(L"<w:p><w:r><w:t>Word</w:t></w:r><w:r><w:rPr><w:rtl/></w:rPr><w:t>" + ro + L"</w:t></w:r></w:p>")), "English run unmarked, Rohingya marked");
  check(xml_lacks_rtl_mark(doc(L"<w:p><w:r><w:rPr><w:rtl/></w:rPr><w:t>" + ro + L"</w:t></w:r><w:r><w:t xml:space=\"preserve\"> " + ro + L"</w:t></w:r></w:p>")), "second Rohingya run unmarked");
  check(!xml_lacks_rtl_mark(doc(L"<w:p><w:pPr><w:rPr><w:rtl/></w:rPr></w:pPr><w:r><w:t>Word</w:t></w:r></w:p>")), "English only");
  check(!xml_lacks_rtl_mark(L"<w:styles><w:r><w:t>" + ro + L"</w:t></w:r></w:styles>"), "text outside the body is not looked at");

  // Signs, digits and spaces: no letters of any script.
  check(has_no_letters(L":"), "colon");
  check(has_no_letters(utf16({0x061B})) && has_no_letters(utf16({0x060C})) && has_no_letters(utf16({0x06D4})), "Rohingya-layout semicolon, comma, full stop");
  check(has_no_letters(utf16({0x10D31, 0x10D32})), "Rohingya digits");
  check(has_no_letters(L" ") && has_no_letters(L"12") && has_no_letters(L"(") && has_no_letters(L"%"), "space, Latin digits, bracket, percent");
  check(!has_no_letters(utf16({0x10D10})), "a Rohingya letter");
  check(!has_no_letters(utf16({0x10D27})), "a tone mark");
  check(!has_no_letters(L"a"), "a Latin letter");
  check(!has_no_letters(L""), "nothing typed");
  check(xml_any_run_lacks_rtl(doc(L"<w:p><w:r><w:t>:</w:t></w:r></w:p>")), "colon without the mark");
  check(!xml_any_run_lacks_rtl(doc(L"<w:p><w:r><w:rPr><w:rtl/></w:rPr><w:t>:</w:t></w:r></w:p>")), "colon with the mark");
  check(xml_any_run_lacks_rtl(doc(L"<w:p><w:r><w:rPr><w:rtl w:val=\"0\"/></w:rPr><w:t>:</w:t></w:r></w:p>")), "colon with the mark turned off");
  check(!xml_any_run_lacks_rtl(doc(L"<w:p><w:pPr><w:bidi/></w:pPr></w:p>")), "no text: nothing to mark");

  // A whole paragraph's XML: its text and which characters carry the right-to-left mark.
  {
    std::wstring text; std::vector<bool> marks;
    const std::wstring r = utf16({0x10D10, 0x10D21});
    check(xml_text_marks(doc(L"<w:p><w:pPr><w:bidi/><w:rPr><w:rtl/></w:rPr></w:pPr><w:r><w:rPr><w:rFonts w:cs=\"RLI Sans\"/><w:rtl/></w:rPr><w:t>" + r +
          L"</w:t></w:r><w:r><w:t xml:space=\"preserve\">: </w:t></w:r></w:p>"), text, marks) &&
          text == r + L": " && marks == std::vector<bool>({true, true, true, true, false, false}), "marked word, unmarked colon and space");
    check(any_unmarked(marks, 4, 6) && !any_unmarked(marks, 0, 4) && !any_unmarked(marks, 6, 9), "which characters lack the mark");
    check(xml_text_marks(doc(L"<w:p><w:r><w:t>a &amp; b &lt;c&gt;</w:t></w:r><w:r><w:rPr><w:rtl w:val=\"0\"/></w:rPr><w:tab/><w:t>x</w:t><w:br/></w:r></w:p>"), text, marks) &&
          text == std::wstring(L"a & b <c>\tx") + (wchar_t)0x0B && !marks[0] && !marks[10], "entities, tab and line break; mark turned off");
    check(xml_text_marks(doc(L"<w:p><w:hyperlink r:id=\"x\"><w:r><w:rPr><w:rtl/></w:rPr><w:t>" + r + L"</w:t></w:r></w:hyperlink><w:r><w:lastRenderedPageBreak/><w:t>z</w:t></w:r></w:p>"), text, marks) &&
          text == r + L"z" && marks[0] && !marks[4], "run inside a link; page break note");
    check(!xml_text_marks(doc(L"<w:p><w:r><w:fldChar w:fldCharType=\"begin\"/></w:r><w:r><w:t>x</w:t></w:r></w:p>"), text, marks), "a field: positions not certain");
    check(!xml_text_marks(doc(L"<w:p><w:r><w:drawing><wp:inline/></w:drawing></w:r></w:p>"), text, marks), "a picture: positions not certain");
    check(!xml_text_marks(L"<w:styles/>", text, marks), "no body");
    check(xml_text_marks(doc(L"<w:p><w:pPr><w:rPr><w:rtl/></w:rPr></w:pPr></w:p>"), text, marks) && text.empty(), "empty paragraph");
    const std::wstring cell = doc(L"<w:tbl><w:tr><w:tc><w:p><w:r><w:t>b1</w:t></w:r></w:p><w:p><w:r><w:t>b2</w:t></w:r></w:p><w:p w:rsidR=\"1\"><w:r><w:rPr><w:rtl/></w:rPr><w:t>b3</w:t></w:r></w:p></w:tc></w:tr></w:tbl>");
    check(xml_text_marks(xml_own_paragraph(cell), text, marks) && text == L"b3" && marks[0], "last line of a table cell: only that line");
    const std::wstring boxed = doc(L"<w:p><w:r><w:t>page</w:t></w:r><w:r><w:pict><v:shape><v:textbox><w:txbxContent><w:p><w:r><w:t>" + r + L"</w:t></w:r></w:p></w:txbxContent></v:textbox></v:shape></w:pict></w:r></w:p>");
    check(!xml_lacks_rtl_mark(xml_own_paragraph(boxed)) && xml_lacks_rtl_mark(boxed), "a text box anchored to the line is not part of it");
    check(xml_own_paragraph(L"<w:styles/>").empty(), "no body, nothing");
    // Word 2024's XML for the only line of a table cell (read on a test machine, 1 Jan 2027): an empty paragraph follows the table.
    const std::wstring one = doc(L"<w:tbl><w:tblPr><w:tblW w:w=\"0\" w:type=\"auto\"/></w:tblPr><w:tr><w:tc><w:tcPr><w:tcW w:w=\"4680\" w:type=\"dxa\"/></w:tcPr><w:p w:rsidR=\"00F105C3\"><w:pPr><w:bidi/><w:rPr><w:rFonts w:ascii=\"RLI Sans\" w:cs=\"RLI Sans\"/></w:rPr></w:pPr><w:r><w:rPr><w:rFonts w:ascii=\"RLI Sans\" w:cs=\"RLI Sans\"/></w:rPr><w:t xml:space=\"preserve\">" + r + L" </w:t></w:r></w:p></w:tc></w:tr></w:tbl><w:p w:rsidR=\"00F105C3\" w:rsidRDefault=\"00F105C3\"/><w:sectPr/>");
    check(xml_paragraph_marks(one, r + L" \r\x07", text, marks) && text == r + L" " && !marks[0], "only line of a table cell, an empty paragraph after the table");
    check(!xml_lacks_rtl_mark(xml_own_paragraph(one)), "the last paragraph alone does not show it (the fault measured)");
    check(xml_paragraph_marks(cell, L"b3\r\x07", text, marks) && text == L"b3" && marks[0], "last line of a table cell, by its text");
    check(xml_paragraph_marks(cell, L"b1\r", text, marks) && text == L"b1" && !marks[0], "an earlier line of the cell, by its text");
    check(!xml_paragraph_marks(cell, L"b4\r", text, marks) && text.empty(), "no paragraph with that text");
    const std::wstring head = doc(L"<w:p w:rsidR=\"00FC1EB9\"><w:pPr><w:pStyle w:val=\"Header\"/><w:bidi/><w:rPr><w:rFonts w:ascii=\"RLI Sans\" w:hAnsi=\"RLI Sans\" w:cs=\"RLI Sans\"/></w:rPr></w:pPr><w:r><w:rPr><w:rFonts w:ascii=\"RLI Sans\" w:hAnsi=\"RLI Sans\" w:cs=\"RLI Sans\"/></w:rPr><w:t xml:space=\"preserve\">" + r + L" </w:t></w:r></w:p><w:sectPr/>");
    check(xml_paragraph_marks(head, r + L" \r", text, marks) && text == r + L" " && !marks[0], "a header line as Word 2024 gives it");
  }

  // Stretches Word must treat as right-to-left text.
  {
    typedef std::vector<std::pair<size_t, size_t>> S;
    const std::wstring a = utf16({0x10D10, 0x10D21}), b = utf16({0x10D13});   // 4 and 2 units long
    check(rtl_stretches(a + L" " + b, false) == S{{0, 7}}, "two words and the space between");
    check(rtl_stretches(a + utf16({0x060C, 0x20}) + b, false) == S{{0, 8}}, "comma and space between two words");
    check(rtl_stretches(a + L": 12 " + b, false) == S{{0, 11}}, "colon and number between two words");
    check(rtl_stretches(a + L": ", false) == S{{0, 4}}, "left-to-right line: signs after the last word are left alone");
    check(rtl_stretches(a + L": ", true) == S{{0, 6}}, "right-to-left line: colon and space after the last word");
    check(rtl_stretches(L"(" + a + L")" + utf16({0x06D4}) + L"\r", true) == S{{0, 7}}, "brackets and full stop, not the line end");
    check(rtl_stretches(L"Word " + a + L" Word", true) == S{{4, 10}}, "the spaces beside English words in a right-to-left line");
    check(rtl_stretches(L"Word " + a + L" Word", false) == S{{5, 9}}, "left-to-right line: the word alone");
    check(rtl_stretches(L"Word2 " + a + L" 3Word", true) == S{{5, 11}}, "digits of an English word stay with it");
    check(rtl_stretches(a + L" Word " + b, true) == S{{0, 5}, {9, 12}}, "an English word between: two stretches");
    check(rtl_stretches(a + L"\r" + b, true) == S{{0, 4}, {5, 7}}, "a line end between: two stretches");
    check(rtl_stretches(a + L"\x07" + b + L"\x07", true) == S{{0, 4}, {5, 7}}, "table cells");
    check(rtl_stretches(utf16({0x10D31, 0x10D32}) + L".", true) == S{{0, 5}}, "Rohingya digits and a full stop");
    check(rtl_stretches(L"Word: 12.", true).empty() && rtl_stretches(L"", true).empty(), "no Rohingya, nothing to mark");
    check(rtl_stretches(a + L" 12.", true) == S{{0, 8}} && rtl_stretches(L"1. " + a, true) == S{{0, 7}}, "a number before or after the words of a right-to-left line");
    check(rtl_stretches(L"Word 12 " + a, true) == S{{4, 12}}, "a number standing on its own beside an English word");
    check(rtl_stretches(L", " + a + L" ; " + b + L" !", true) == S{{0, 13}}, "signs on both sides and between");
    bool sound = true;   // never overlapping, never over a line end, always holding Rohingya at both ends of the core
    unsigned seed = 7;
    const wchar_t pool[] = {0xD803, 0xDD10, L' ', L':', L'1', L'W', L'\r', 0x060C, 0xDD27, L'('};
    for (int n = 0; n < 20000 && sound; n++) {
      std::wstring t;
      for (int k = 0; k < 12; k++) { seed = seed * 1103515245u + 12345u; t += pool[(seed >> 16) % 10]; }
      for (int rtl = 0; rtl < 2 && sound; rtl++) {
        size_t prev = 0;
        for (auto &st : rtl_stretches(t, rtl != 0)) {
          if (st.first < prev || st.second <= st.first || st.second > t.size()) sound = false;
          bool rohingya = false;
          for (size_t i = st.first; i < st.second && sound; i++) {
            if (t[i] == L'\r') sound = false;
            if (!is_rohingya_at(t, i) && t[i] == L'W') sound = false;
            if (is_rohingya_at(t, i)) rohingya = true;
          }
          if (!rohingya) sound = false;
          prev = st.second;
        }
      }
    }
    check(sound, "20,000 random lines: stretches are in order, hold Rohingya, and never take English or a line end");
  }


  // Stack heights: never lower than the font's real stack (or Word would still cut a mark), and at most the
  // difference between the tallest and the lowest first mark higher.
  std::ifstream in(argc > 1 ? argv[1] : "stacks.txt");
  std::string line; int stacks = 0, whole = 0, worst_over = 0, under = 0;
  while (std::getline(in, line)) {
    std::istringstream ls(line); std::vector<std::string> f; std::string tok;
    while (ls >> tok) f.push_back(tok);
    if (f.size() < 4) continue;
    const bool split = f.back() == "1";             // HarfBuzz broke the cluster: its marks do not all stack
    const int real = std::stoi(f[f.size() - 2]);
    const int count = (int)f.size() - 3;
    std::wstring t;
    for (size_t i = 0; i + 2 < f.size(); i++) {
      unsigned c = (unsigned)std::stoul(f[i], nullptr, 16) - 0x10000;
      t += (wchar_t)(0xD800 + (c >> 10)); t += (wchar_t)(0xDC00 + (c & 0x3FF));
    }
    const int ours = stack_top(t, 2, count);
    stacks++;
    if (ours < real) { under++; if (under <= 5) std::printf("FAIL stack %s: ours %d, font %d\n", line.c_str(), ours, real); }
    if (!split) { whole++; if (ours - real > worst_over) worst_over = ours - real; }
  }
  {   // a comment written back for Word
    const std::wstring R1 = L"\xD803\xDD10\xD803\xDD07", R2 = L"\xD803\xDD31\xD803\xDD32";
    const std::wstring head = L"<w:wordDocument xml:space=\"preserve\" xmlns:w=\"http://schemas.microsoft.com/office/word/2003/wordml\">"
                              L"<w:styles><w:style w:type=\"paragraph\" w:styleId=\"CommentText\"><w:name w:val=\"annotation text\"/></w:style></w:styles><w:body>";
    const std::wstring PR = L"<w:p><w:pPr><w:pStyle w:val=\"CommentText\"/><w:bidi/><w:jc w:val=\"right\"/></w:pPr>", PL = L"<w:p><w:pPr><w:pStyle w:val=\"CommentText\"/></w:pPr>";
    const std::wstring mark = L"<w:r><w:rPr><w:rFonts w:ascii=\"RLI Sans\" w:h-ansi=\"RLI Sans\" w:cs=\"RLI Sans\"/><w:rtl/></w:rPr>";
    const std::wstring tail = L"</w:body></w:wordDocument>";
    check(wordtext::comment_xml(R1 + L"\x060C " + R2 + L" Word", L"RLI Sans") ==
          head + PR + mark + L"<w:t>" + R1 + L"\x060C " + R2 + L" </w:t></w:r><w:r><w:t>Word</w:t></w:r></w:p>" + tail,
          "comment: Rohingya stretch marked, English word plain, paragraph right-to-left");
    check(wordtext::comment_xml(L"a<b & " + R1, L"RLI Sans") ==
          head + PL + L"<w:r><w:t>a&lt;b &amp; </w:t></w:r>" + mark + L"<w:t>" + R1 + L"</w:t></w:r></w:p>" + tail,
          "comment: English-first paragraph stays left-to-right, signs escaped");
    check(wordtext::comment_xml(R1 + L"\r" + L"abc\r", L"RLI Sans") ==
          head + PR + mark + L"<w:t>" + R1 + L"</w:t></w:r></w:p>" + PL + L"<w:r><w:t>abc</w:t></w:r></w:p>" + tail,
          "comment: two paragraphs, no empty one added");
    check(wordtext::comment_xml(L"", L"RLI Sans") == head + PL + L"</w:p>" + tail, "comment: empty text is one empty paragraph");
    check(wordtext::starts_with_rohingya(L"(12) " + R1) && !wordtext::starts_with_rohingya(L"a " + R1) && !wordtext::starts_with_rohingya(L"12."),
          "first letter decides");
    check(wordtext::is_plain_text(R1 + L"\r\tabc") && !wordtext::is_plain_text(R1 + L"\x0013") && !wordtext::is_plain_text(L"a\xFFFC"),
          "objects and fields are not plain text");
  }
  check(stacks > 4000, "stack list read");
  check(under == 0, "no stack taller than the keyboard allows for");
  check(worst_over <= 120, "room allowed is at most 120 units more than needed");
  std::printf("%d stacks (%d whole), most room over the need: %d units\n", stacks, whole, worst_over);
  std::printf("%d checks, %d failed\n", checks, fails);
  return fails ? 1 : 0;
}
