package com.shofialom.rohingyakeyboard;

/**
 * Bridge to the keyboard engine written in Rust (librsk.so, source: engine-rust and engine-android).
 * The engine holds every typing rule: allowed marks, automatic Sakin, the standard typing helpers,
 * Delete steps, cursor steps and word suggestions. It has no network access and stores nothing.
 */
final class Engine {
  /** True when the native engine loaded. When it did not (a damaged installation, an unknown processor),
   *  the keyboard still types every key, without rules or suggestions, instead of closing. */
  static final boolean NATIVE;
  static {
    boolean ok;
    try { System.loadLibrary("rsk"); ok = true; } catch (Throwable t) { ok = false; android.util.Log.e("RohingyaKeyboard", "engine not loaded", t); }
    NATIVE = ok;
  }
  private Engine() {}

  /** Separator used in returned strings. */
  static final String SEP = "\u0001";

  /** Types one key after {@code before}. Returns "delete SEP insert SEP message SEP sakinAdded". */
  static String put(String before, String input, boolean textField) {
    if (!NATIVE) return "0" + SEP + input + SEP + SEP + "0";
    try { return nPut(before, input, textField); } catch (Throwable t) { return "0" + SEP + input + SEP + SEP + "0"; }
  }
  /** Code points that Delete removes before the cursor. */
  static int deleteLen(String before) {
    if (!NATIVE) return 1;
    try { return nDeleteLen(before); } catch (Throwable t) { return 1; }
  }
  /** Word suggestions for the word before the cursor, separated by SEP. */
  static String suggest(String before, int max) {
    if (!NATIVE) return "";
    try { return nSuggest(before, max); } catch (Throwable t) { return ""; }
  }
  /** Length in code points of the word being typed before the cursor. */
  static int currentWordLen(String before) {
    if (!NATIVE) return 0;
    try { return nCurrentWordLen(before); } catch (Throwable t) { return 0; }
  }
  /** Hold-menu choices of a key, separated by SEP. */
  static String hold(String key) {
    if (!NATIVE) {
      // Without the engine only the three letters with a second form keep a hold menu.
      if ("\uD803\uDC16".equals(key)) return "\uD803\uDC17";   // Wa -> Kinna Wa
      if ("\uD803\uDC18".equals(key)) return "\uD803\uDC19";   // Ya -> Kinna Ya
      if ("\uD803\uDC15".equals(key)) return "\uD803\uDC23";   // Na -> Nakhon Na
      return "";
    }
    try { return nHold(key); } catch (Throwable t) { return ""; }
  }
  /** Code points to step back so the cursor stays outside a letter and its marks. */
  static int stepBack(String before) {
    if (!NATIVE) return 1;
    try { return nStepBack(before); } catch (Throwable t) { return 1; }
  }
  /** Code points to step forward so the cursor stays outside a letter and its marks. */
  static int stepForward(String after) {
    if (!NATIVE) return 1;
    try { return nStepForward(after); } catch (Throwable t) { return 1; }
  }

  private static native String nPut(String before, String input, boolean textField);
  private static native int nDeleteLen(String before);
  private static native String nSuggest(String before, int max);
  private static native int nCurrentWordLen(String before);
  private static native String nHold(String key);
  private static native int nStepBack(String before);
  private static native int nStepForward(String after);

  static String[] split(String s) {
    if (s == null || s.isEmpty()) return new String[0];
    return s.split(SEP, -1);
  }
}
