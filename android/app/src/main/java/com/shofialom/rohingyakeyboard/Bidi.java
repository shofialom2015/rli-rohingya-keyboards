package com.shofialom.rohingyakeyboard;

/**
 * Right-to-left start of a line, like Arabic and Urdu keyboards.
 * A text field decides the direction of each line from its first strong letter. On an empty line that has no letter yet,
 * the keyboard adds one invisible RIGHT-TO-LEFT MARK (U+200F, the Unicode standard character for this purpose) so that
 * the line starts at the right. The mark is added only by the Rohingya pages, only in ordinary text fields (never in
 * password, e-mail, web address or number fields), and it is removed again when the line starts with an English letter.
 */
final class Bidi {
  static final char RLM = '\u200F';
  private Bidi() {}

  static boolean isR(int cp) {
    if (cp >= 0x10D00 && cp <= 0x10D3F) return Character.getDirectionality(cp) != Character.DIRECTIONALITY_NONSPACING_MARK && !(cp >= 0x10D30 && cp <= 0x10D39);
    byte d = Character.getDirectionality(cp);
    return d == Character.DIRECTIONALITY_RIGHT_TO_LEFT || d == Character.DIRECTIONALITY_RIGHT_TO_LEFT_ARABIC;
  }
  static boolean isL(int cp) { return Character.getDirectionality(cp) == Character.DIRECTIONALITY_LEFT_TO_RIGHT; }

  /** The current line: the text after the last line break. */
  static String line(String b) { return b.substring(b.lastIndexOf('\n') + 1); }

  /** 1 = first strong letter right-to-left, -1 = left-to-right, 0 = no strong letter. The mark counts as right-to-left. */
  static int dir(String s) {
    for (int i = 0; i < s.length(); ) {
      int cp = s.codePointAt(i);
      if (isR(cp)) return 1;
      if (isL(cp)) return -1;
      i += Character.charCount(cp);
    }
    return 0;
  }
  private static int firstCp(String s) { return s.isEmpty() ? -1 : s.codePointAt(0); }

  /** True when a mark must go before {@code ins}: the line has no strong letter yet and the key itself is not a letter. */
  static boolean markBefore(String b, String ins) {
    if (ins.isEmpty() || ins.charAt(0) == '\n') return false;
    if (dir(line(b)) != 0) return false;
    int cp = firstCp(ins);
    return !isR(cp) && !isL(cp);
  }

  /** True when the line holds only the mark and neutral signs, and an English letter is about to start it: the mark must go. */
  static boolean dropMark(String b, String s) {
    String p = line(b);
    if (p.indexOf(RLM) < 0 || dir(p.replace(String.valueOf(RLM), "")) != 0) return false;
    return isL(firstCp(s));
  }

  /** The last strong letter of {@code s}: 1 = right-to-left, -1 = left-to-right, 0 = none. */
  static int lastDir(String s) {
    for (int i = s.length(); i > 0; ) {
      int cp = s.codePointBefore(i);
      if (isR(cp)) return 1;
      if (isL(cp)) return -1;
      i -= Character.charCount(cp);
    }
    return 0;
  }

  /**
   * True when a mark must go after {@code ins}: a punctuation sign (not a space, not a digit) that ends a Rohingya phrase
   * inside a line that runs left to right (it starts with English). Without the mark the sign would jump to the far side
   * of the phrase. This is the W3C advice for Arabic phrases in English text.
   */
  static boolean markAfter(String b, String ins) {
    if (ins.isEmpty() || ins.codePointCount(0, ins.length()) != 1) return false;
    int cp = ins.codePointAt(0);
    if (isR(cp) || isL(cp) || Character.isWhitespace(cp) || Character.isDigit(cp)) return false;
    byte d = Character.getDirectionality(cp);
    if (d == Character.DIRECTIONALITY_ARABIC_NUMBER || d == Character.DIRECTIONALITY_EUROPEAN_NUMBER || d == Character.DIRECTIONALITY_NONSPACING_MARK) return false;
    String p = line(b);
    return dir(p) == -1 && lastDir(p) == 1;
  }

  /** After Enter: the new line starts at the right unless the line just ended is English. */
  static boolean markAfterEnter(String b) { return dir(line(b)) >= 0; }

  /** True when the character before the cursor is the mark (Delete removes it together with the character before it). */
  static boolean endsWithMark(String b) { return !b.isEmpty() && b.charAt(b.length() - 1) == RLM; }
}
