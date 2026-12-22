package com.shofialom.rohingyakeyboard;

import android.content.res.Configuration;
import android.graphics.Typeface;
import android.inputmethodservice.InputMethodService;
import android.media.AudioManager;
import android.os.Build;
import android.text.InputType;
import android.view.HapticFeedbackConstants;
import android.view.KeyEvent;
import android.view.View;
import android.view.WindowInsets;
import android.view.inputmethod.EditorInfo;
import android.view.inputmethod.ExtractedText;
import android.view.inputmethod.ExtractedTextRequest;
import android.view.inputmethod.InputConnection;
import android.widget.FrameLayout;

/**
 * RLI Rohingya Phonetic: the Android input method service.
 * The keys are drawn natively ({@link KeyboardView}); every typing rule runs in the Rust engine ({@link Engine}).
 * This service never uses the network and stores nothing that is typed.
 */
public class RohingyaIme extends InputMethodService implements KeyboardView.Host {
  private KeyboardView view;
  private FrameLayout holder;
  private Typeface font;
  private String field = "msg", action = "ret";
  private boolean multiLine;
  private long lastEditAt;   // when the keyboard itself last changed the text (its own selection echo needs no new suggestions)
  private AudioManager audio;
  private int selStart = -1, selEnd = -1; // selection as last reported by the application

  @Override public void onCreate() {
    super.onCreate();
    try { font = Typeface.createFromAsset(getAssets(), "fonts/RLISans-Regular.ttf"); } catch (Exception e) { font = Typeface.DEFAULT; }
    // SPEED: load the built-in word list now, off the main thread, so the first key press does not pay for it.
    new Thread(() -> Engine.suggest("", 1), "rsk-warmup").start();
  }

  @Override public View onCreateInputView() {
    view = new KeyboardView(this, this, font);
    holder = new FrameLayout(this);
    holder.addView(view, new FrameLayout.LayoutParams(FrameLayout.LayoutParams.MATCH_PARENT, FrameLayout.LayoutParams.WRAP_CONTENT));
    holder.setBackgroundColor(dark() ? 0xFF2B2B2D : 0xFFE2E3E7);
    // Keep the bottom key row above the navigation bar (edge-to-edge) and clear of the camera cut-out.
    holder.setOnApplyWindowInsetsListener((v, in) -> {
      int l, r, b;
      if (Build.VERSION.SDK_INT >= 30) {
        android.graphics.Insets i = in.getInsets(WindowInsets.Type.navigationBars() | WindowInsets.Type.displayCutout());
        android.graphics.Insets j = in.getInsetsIgnoringVisibility(WindowInsets.Type.navigationBars());
        l = Math.max(i.left, j.left); r = Math.max(i.right, j.right); b = Math.max(i.bottom, j.bottom);
      } else { l = in.getSystemWindowInsetLeft(); r = in.getSystemWindowInsetRight(); b = in.getSystemWindowInsetBottom(); }
      v.setPadding(l, 0, r, b);
      return in;
    });
    holder.post(() -> { if (holder != null) holder.requestApplyInsets(); });
    configure(true);
    return holder;
  }

  /** Navigation bar under the keyboard in the keyboard's own colour, without the system's grey scrim, with dark
   *  buttons in light mode (as Gboard does), so the keyboard does not look pressed against a grey band. */
  private void tintNavBar() {
    try {
      android.view.Window w = getWindow().getWindow();
      if (w == null) return;
      boolean dk = dark();
      w.setNavigationBarColor(dk ? 0xFF2B2B2D : 0xFFE2E3E7);
      if (Build.VERSION.SDK_INT >= 29) w.setNavigationBarContrastEnforced(false);
      if (Build.VERSION.SDK_INT >= 30) {
        android.view.WindowInsetsController c = w.getInsetsController();
        if (c != null) c.setSystemBarsAppearance(dk ? 0 : android.view.WindowInsetsController.APPEARANCE_LIGHT_NAVIGATION_BARS,
            android.view.WindowInsetsController.APPEARANCE_LIGHT_NAVIGATION_BARS);
      } else if (Build.VERSION.SDK_INT >= 26) {
        View d = w.getDecorView(); int f = d.getSystemUiVisibility();
        d.setSystemUiVisibility(dk ? f & ~View.SYSTEM_UI_FLAG_LIGHT_NAVIGATION_BAR : f | View.SYSTEM_UI_FLAG_LIGHT_NAVIGATION_BAR);
      }
    } catch (Throwable ignored) { }
  }

  @Override public void onWindowShown() {
    super.onWindowShown();
    tintNavBar();
    if (holder == null || Build.VERSION.SDK_INT < 30) return;
    View d = getWindow().getWindow().getDecorView();
    WindowInsets wi = d.getRootWindowInsets();
    if (wi == null) return;
    android.graphics.Insets j = wi.getInsetsIgnoringVisibility(WindowInsets.Type.navigationBars());
    holder.setPadding(Math.max(holder.getPaddingLeft(), j.left), 0, Math.max(holder.getPaddingRight(), j.right), Math.max(holder.getPaddingBottom(), j.bottom));
  }

  @Override public boolean onEvaluateFullscreenMode() { return false; }

  @Override public void onConfigurationChanged(Configuration c) {
    super.onConfigurationChanged(c);
    if (holder != null) holder.setBackgroundColor(dark() ? 0xFF2B2B2D : 0xFFE2E3E7);
    tintNavBar();
    configure(false);
  }

  private boolean dark() { return (getResources().getConfiguration().uiMode & Configuration.UI_MODE_NIGHT_MASK) == Configuration.UI_MODE_NIGHT_YES; }
  private boolean tablet() { return getResources().getConfiguration().smallestScreenWidthDp >= 600; }
  private boolean landscape() { return getResources().getConfiguration().orientation == Configuration.ORIENTATION_LANDSCAPE; }

  private void configure(boolean reset) {
    if (view == null) return;
    view.configure(field, action, dark(), tablet(), landscape(), reset);
    refreshSuggestions();
  }

  @Override public void onStartInputView(EditorInfo info, boolean restarting) {
    super.onStartInputView(info, restarting);
    if (view != null) view.resetTouch();
    if (holder != null) holder.requestApplyInsets();
    Stats.touch(this);
    // SPEED: the selection is tracked locally from here on (onUpdateSelection), so no key press has to ask the application for it.
    selStart = info.initialSelStart; selEnd = info.initialSelEnd;
    int t = info.inputType, cls = t & InputType.TYPE_MASK_CLASS, var = t & InputType.TYPE_MASK_VARIATION;
    String b = "msg";
    if (cls == InputType.TYPE_CLASS_NUMBER || cls == InputType.TYPE_CLASS_PHONE || cls == InputType.TYPE_CLASS_DATETIME) b = "num";
    else if (cls == InputType.TYPE_CLASS_TEXT) {
      if (var == InputType.TYPE_TEXT_VARIATION_PASSWORD || var == InputType.TYPE_TEXT_VARIATION_VISIBLE_PASSWORD || var == InputType.TYPE_TEXT_VARIATION_WEB_PASSWORD) b = "pass";
      // Every other box, email and web address/search included, starts with the Rohingya keys; the globe key switches
      // to English. Password boxes keep the English keys.
    }
    String a = "ret";
    int ia = info.imeOptions & EditorInfo.IME_MASK_ACTION;
    boolean noEnter = (info.imeOptions & EditorInfo.IME_FLAG_NO_ENTER_ACTION) != 0;
    if (!noEnter) {
      if (ia == EditorInfo.IME_ACTION_SEARCH) a = "search";
      else if (ia == EditorInfo.IME_ACTION_GO) a = "go";
      else if (ia == EditorInfo.IME_ACTION_SEND) a = "send";
      else if (ia == EditorInfo.IME_ACTION_NEXT || ia == EditorInfo.IME_ACTION_PREVIOUS) a = "next";
      else if (ia == EditorInfo.IME_ACTION_DONE) a = "done";
    }
    if ((t & InputType.TYPE_TEXT_FLAG_MULTI_LINE) != 0 && a.equals("done")) a = "ret";
    multiLine = (t & InputType.TYPE_TEXT_FLAG_MULTI_LINE) != 0;
    boolean changed = !b.equals(field) || !a.equals(action) || !restarting;
    field = b; action = a;
    configure(changed);
  }

  @Override public void onFinishInputView(boolean finishing) { super.onFinishInputView(finishing); if (view != null) view.resetTouch(); }
  @Override public void onWindowHidden() { super.onWindowHidden(); if (view != null) view.resetTouch(); }

  @Override public void onUpdateSelection(int os, int oe, int ns, int ne, int cs, int ce) {
    super.onUpdateSelection(os, oe, ns, ne, cs, ce);
    selStart = ns; selEnd = ne;
    // Right after the keyboard's own edit the suggestions were already computed from the new text.
    if (android.os.SystemClock.uptimeMillis() - lastEditAt > 250) refreshSuggestions();
  }

  // ---- text access ----
  /** The text before the cursor. SPEED: one call to the application instead of two (the selection is known locally). */
  private String before() {
    InputConnection ic = getCurrentInputConnection();
    if (ic == null) return "";
    if (hasSelection()) return "";
    CharSequence t = ic.getTextBeforeCursor(60, 0);
    if (t == null) return "";
    String s = t.toString();
    if (!s.isEmpty() && Character.isLowSurrogate(s.charAt(0))) s = s.substring(1);
    return s;
  }
  /** SPEED: answered from the selection the application last reported (no round trip). Only when the application
   *  never reported one is it asked. */
  private boolean hasSelection() {
    if (selStart >= 0 && selEnd >= 0) return selStart != selEnd;
    InputConnection ic = getCurrentInputConnection();
    if (ic == null) return false;
    CharSequence sel = ic.getSelectedText(0);
    return sel != null && sel.length() > 0;
  }
  private void apply(int deleteCodePoints, String insert) { apply(deleteCodePoints, insert, null); }
  /** Applies one edit. {@code b} is the text before the cursor when already known (saves a round trip to the application). */
  private void apply(int deleteCodePoints, String insert, String b) {
    InputConnection ic = getCurrentInputConnection();
    if (ic == null) return;
    lastEditAt = android.os.SystemClock.uptimeMillis();
    ic.beginBatchEdit();
    if (deleteCodePoints > 0) {
      if (b == null) b = before();
      int chars = b.length() - b.offsetByCodePoints(b.length(), -Math.min(deleteCodePoints, b.codePointCount(0, b.length())));
      ic.deleteSurroundingText(chars, 0);
    }
    if (insert != null && !insert.isEmpty()) ic.commitText(insert, 1);
    ic.endBatchEdit();
  }
  private void refreshSuggestions() {
    if (view == null) return;
    if (!view.textField() || hasSelection()) { view.setSuggestions(null); return; }
    view.setSuggestions(Engine.split(Engine.suggest(before(), 3)));
  }
  /** Suggestions from text already known, without asking the application again. */
  private void suggestFrom(String before) {
    if (view == null) return;
    if (!view.textField()) { view.setSuggestions(null); return; }
    view.setSuggestions(Engine.split(Engine.suggest(before, 3)));
  }
  /** The text before the cursor after an edit, computed locally. */
  private static String after(String b, int del, String ins) {
    int keep = b.length() - b.offsetByCodePoints(b.length(), -Math.min(del, b.codePointCount(0, b.length())));
    return b.substring(0, b.length() - keep) + ins;
  }

  // ---- KeyboardView.Host ----
  @Override public void type(String s) {
    if (hasSelection()) { InputConnection ic = getCurrentInputConnection(); if (ic != null) ic.commitText("", 1); collapse(); }
    String b = before();
    // No hidden direction marks: the keyboard never adds or removes
    // U+200F/U+200E; the application decides the direction of each line, as with every other keyboard.
    String[] r = Engine.split(Engine.put(b, s, view.textField()));
    if (r.length < 4) return;
    int del = num(r[0]); String ins = r[1], msg = r[2];
    // A refused key does nothing: no text, no message (rule of the Institute, 17 December 2026).
    if (del == 0 && ins.isEmpty()) { if (msg.isEmpty()) view.afterType(); return; }
    apply(del, ins, b);
    if (" ".equals(s) && ins.indexOf('\u06D4') >= 0 || ".".equals(s) && ins.indexOf('\u2026') >= 0) view.afterSpace();
    view.afterType();
    suggestFrom(after(b, del, ins));
  }

  @Override public void raw(String s) {
    InputConnection ic = getCurrentInputConnection();
    if (ic == null) return;
    lastEditAt = android.os.SystemClock.uptimeMillis(); ic.commitText(s, 1); view.setSuggestions(null);
  }

  @Override public void delete() {
    InputConnection ic = getCurrentInputConnection();
    if (ic == null) return;
    if (hasSelection()) { lastEditAt = android.os.SystemClock.uptimeMillis(); ic.commitText("", 1); collapse(); view.setSuggestions(null); return; }
    String b = before();
    if (b.isEmpty()) { sendDownUpKeyEvents(KeyEvent.KEYCODE_DEL); return; }
    int n;
    // The invisible right-to-left mark goes together with the character before it, so Delete never seems to do nothing.
    if (Bidi.endsWithMark(b)) { String c = b.substring(0, b.length() - 1); n = 1 + (c.isEmpty() ? 0 : Math.max(1, Engine.deleteLen(c))); }
    else n = Math.max(1, Engine.deleteLen(b));
    apply(n, "", b);
    suggestFrom(after(b, n, ""));
  }

  /** The selected text was just replaced: the cursor now stands where the selection began (known before the application reports it). */
  private void collapse() { int s = Math.min(selStart, selEnd); selStart = selEnd = s; }

  /** A number from the engine, or 0 when the text is not a number. */
  private static int num(String s) { try { return Integer.parseInt(s); } catch (NumberFormatException e) { return 0; } }

  @Override public void enter() {
    InputConnection ic = getCurrentInputConnection();
    if (ic == null) return;
    EditorInfo ei = getCurrentInputEditorInfo();
    int ia = ei == null ? EditorInfo.IME_ACTION_NONE : ei.imeOptions & EditorInfo.IME_MASK_ACTION;
    boolean plainEnter = "ret".equals(action) || ia == EditorInfo.IME_ACTION_NONE || ia == EditorInfo.IME_ACTION_UNSPECIFIED;
    // The engine adds the automatic Sakin before the line break or the action.
    String b0 = before();
    String[] r = Engine.split(Engine.put(b0, "\n", view.textField()));
    // If the engine gave no usable answer, the key still works as a plain Enter or action.
    int del = r.length >= 4 ? num(r[0]) : 0;
    String ins = r.length >= 4 ? r[1] : "\n";
    if (plainEnter) {
      // In a multi-line box the line break goes in the same commit as the automatic Sakin (no hidden direction mark).
      if (ins.endsWith("\n") && multiLine) apply(del, ins, b0);
      else if (ins.endsWith("\n")) { apply(del, ins.substring(0, ins.length() - 1)); sendDownUpKeyEvents(KeyEvent.KEYCODE_ENTER); }
      else apply(del, ins);
    } else {
      apply(del, ins.endsWith("\n") ? ins.substring(0, ins.length() - 1) : ins);
      ic.performEditorAction(ia);
    }
    view.setSuggestions(null);
  }

  @Override public void suggestion(String word) {
    String b = before();
    if (word.startsWith("= ")) { apply(0, word.substring(2), b); view.afterType(); view.setSuggestions(null); return; }
    int n = Engine.currentWordLen(b);
    apply(n, word + " ", b);
    view.afterType(); view.setSuggestions(null);
  }

  /** The globe key: next keyboard on a tap, the system keyboard picker on a hold or when no switch is possible. */
  @Override public void globe(boolean picker) {
    dropLoneMark();
    try {
      if (!picker) {
        boolean done = false;
        if (Build.VERSION.SDK_INT >= 28) done = switchToNextInputMethod(false);
        else {
          android.view.inputmethod.InputMethodManager imm = (android.view.inputmethod.InputMethodManager) getSystemService(INPUT_METHOD_SERVICE);
          android.os.IBinder token = getWindow() == null || getWindow().getWindow() == null ? null : getWindow().getWindow().getAttributes().token;
          if (imm != null && token != null) done = imm.switchToNextInputMethod(token, false);
        }
        if (done) return;
      }
      android.view.inputmethod.InputMethodManager imm = (android.view.inputmethod.InputMethodManager) getSystemService(INPUT_METHOD_SERVICE);
      if (imm != null) imm.showInputMethodPicker();
    } catch (Exception ignored) { }
  }

  @Override public void cursor(int dir) {
    // The cursor is moved with setSelection inside the field, never with arrow keys (which can move the focus
    // to another field). The finger direction is visual: in a right-to-left paragraph, moving the finger to the
    // right goes back in the text.
    InputConnection ic = getCurrentInputConnection();
    if (ic == null) return;
    // SPEED: the old code asked for the WHOLE text of the field (getExtractedText) on every cursor step, then two more
    // calls. Now: Android 12+ one call (getSurroundingText) gives the text on both sides and the cursor position;
    // older phones use the position reported by the application plus two short reads.
    int pos = -1; String b = null, a = null;
    if (Build.VERSION.SDK_INT >= 31) {
      android.view.inputmethod.SurroundingText st = ic.getSurroundingText(60, 60, 0);
      if (st != null && st.getSelectionStart() >= 0) {
        CharSequence all = st.getText(); int s0 = st.getSelectionStart(), s1 = st.getSelectionEnd();
        b = all.subSequence(0, Math.min(s0, s1)).toString(); a = all.subSequence(Math.max(s0, s1), all.length()).toString();
        if (st.getOffset() >= 0) pos = st.getOffset() + Math.min(s0, s1);
      }
    }
    if (pos < 0) {
      // Android 7 to 11: the exact position as before (the reported one can lag behind fast slides).
      android.view.inputmethod.ExtractedText et = ic.getExtractedText(new android.view.inputmethod.ExtractedTextRequest(), 0);
      if (et != null && et.selectionStart >= 0) pos = Math.min(et.selectionStart, et.selectionEnd) + et.startOffset;
      else if (selStart >= 0) pos = Math.min(selStart, selEnd);
    }
    if (pos < 0) return;
    if (b == null) {
      CharSequence bs = ic.getTextBeforeCursor(60, 0), as = ic.getTextAfterCursor(60, 0);
      b = bs == null ? "" : bs.toString(); a = as == null ? "" : as.toString();
    }
    boolean rtl = paragraphRtl(b, a);
    boolean forward = (dir > 0) != rtl;
    // The invisible right-to-left mark is stepped over together with the next character, so no slide step seems lost.
    int skip = 0;
    if (forward && !a.isEmpty() && a.charAt(0) == Bidi.RLM) { a = a.substring(1); pos += 1; skip = 1; }
    if (!forward && Bidi.endsWithMark(b)) { b = b.substring(0, b.length() - 1); pos -= 1; skip = 1; }
    int newPos;
    if (forward && a.isEmpty() && skip > 0) newPos = pos;
    else if (!forward && b.isEmpty() && skip > 0) newPos = pos;
    else if (forward) { if (a.isEmpty()) return; int cps = Math.max(1, Engine.stepForward(a)); newPos = pos + a.offsetByCodePoints(0, Math.min(cps, a.codePointCount(0, a.length()))); }
    else { if (b.isEmpty()) return; int cps = Math.max(1, Engine.stepBack(b)); newPos = pos - (b.length() - b.offsetByCodePoints(b.length(), -Math.min(cps, b.codePointCount(0, b.length())))); }
    newPos = Math.max(0, newPos);
    ic.setSelection(newPos, newPos);
    selStart = selEnd = newPos;
  }
  /** Direction of the current paragraph: the first strong character after the last line break before the cursor, else the first after it. */
  private static boolean paragraphRtl(String b, String a) {
    int nl = b.lastIndexOf('\n');
    String para = b.substring(nl + 1) + a;
    int i = 0;
    while (i < para.length()) {
      int cp = para.codePointAt(i);
      byte dr = Character.getDirectionality(cp);
      if (dr == Character.DIRECTIONALITY_RIGHT_TO_LEFT || dr == Character.DIRECTIONALITY_RIGHT_TO_LEFT_ARABIC || (cp >= 0x10D00 && cp <= 0x10D3F)) return true;
      if (dr == Character.DIRECTIONALITY_LEFT_TO_RIGHT) return false;
      i += Character.charCount(cp);
    }
    return false;
  }

  /** Before another keyboard takes over: an empty line that holds only the right-to-left mark loses it, so English typed
   *  with the other keyboard starts at the left. */
  private void dropLoneMark() {
    // Nothing to do: the keyboard adds no direction marks.
  }


  private long soundCheckedAt; private boolean soundOn;
  private boolean touchSounds() {
    long now = android.os.SystemClock.uptimeMillis();
    if (now - soundCheckedAt > 5000) {
      soundCheckedAt = now;
      try { soundOn = android.provider.Settings.System.getInt(getContentResolver(), android.provider.Settings.System.SOUND_EFFECTS_ENABLED, 0) == 1; } catch (Exception e) { soundOn = false; }
    }
    return soundOn;
  }

  @Override public void tap() {
    // Light key click that follows the phone's own "Touch feedback" setting, like Gboard.
    if (view != null) view.performHapticFeedback(android.os.Build.VERSION.SDK_INT >= 27 ? HapticFeedbackConstants.KEYBOARD_PRESS : HapticFeedbackConstants.KEYBOARD_TAP);
    // Key sound only when "Touch sounds" is on in the phone settings, at the system volume.
    if (touchSounds()) {
      if (audio == null) audio = (AudioManager) getSystemService(AUDIO_SERVICE); AudioManager am = audio;
      if (am != null) am.playSoundEffect(AudioManager.FX_KEYPRESS_STANDARD, -1f);
    }
  }

  /** The cursor position, used by tests. */
  int cursorPosition() {
    InputConnection ic = getCurrentInputConnection();
    if (ic == null) return -1;
    ExtractedText et = ic.getExtractedText(new ExtractedTextRequest(), 0);
    return et == null ? -1 : et.selectionStart;
  }
}
