package com.shofialom.rohingyakeyboard;

import android.content.Context;
import android.graphics.Canvas;
import android.graphics.Paint;
import android.graphics.Path;
import android.graphics.RectF;
import android.graphics.Typeface;
import android.os.Handler;
import android.os.Looper;
import android.os.SystemClock;
import android.view.HapticFeedbackConstants;
import android.view.MotionEvent;
import android.view.View;
import java.io.BufferedReader;
import java.io.InputStreamReader;
import java.util.ArrayList;
import java.util.List;

/**
 * The keys of RLI Rohingya Phonetic, drawn natively by Android's graphics engine.
 * Layout, hold menus and behaviour match the approved design (keyboard test page).
 * All typing rules are applied by the Rust engine through {@link Engine}.
 */
final class KeyboardView extends View {

  /** What the keyboard asks the input method service to do. */
  interface Host {
    void type(String s);           // one key or one hold choice, passed through the engine
    void raw(String s);            // text that bypasses the rules (emoji)
    void delete();
    void enter();
    void suggestion(String word);
    void globe(boolean picker);  // switch the input method (tap) or open the picker (hold)
    void cursor(int visualDir);    // -1 visual left, +1 visual right
    void tap();                    // haptic and sound feedback
  }

  // Pages
  static final int LETTERS = 0, SHIFT = 1, NUM = 2, SYM = 3, EMOJI = 4, EN = 5, EN_NUM = 6, EN_SYM = 7, PAD = 8;
  // Key kinds
  private static final int CH = 0, K_SHIFT = 1, K_DEL = 2, K_NUM = 3, K_ABC = 4, K_SYM = 5, K_EMOJI = 6, K_SPACE = 7,
      K_RET = 8, K_ENSH = 9, K_ENNUM = 10, K_EMCAT = 11, K_EMO_CH = 12, K_GLOBE = 13, K_BLANK = 14;

  private static String cp(int c) { return new String(Character.toChars(c)); }
  private static String cps(int... c) { StringBuilder b = new StringBuilder(); for (int x : c) b.appendCodePoint(x); return b.toString(); }
  private static String[] row(int... c) { String[] r = new String[c.length]; for (int i = 0; i < c.length; i++) r[i] = cp(c[i]); return r; }
  private static String[] chars(String s) { String[] r = new String[s.length()]; for (int i = 0; i < s.length(); i++) r[i] = String.valueOf(s.charAt(i)); return r; }

  /** RLI Rohingya Phonetic layout 1.0: the letters sit on the same keys as on the RLI computer
   *  layout, in US English rows of 10, 9 and 7 keys. Source of truth: desktop/layout/layoutD.json. */
  private static final String[][] L_ROWS = {
      row(0x10D1B, 0x10D16, 0x10D20, 0x10D0C, 0x10D03, 0x10D18, 0x10D1F, 0x10D1E, 0x10D21, 0x10D02),
      row(0x10D1D, 0x10D0F, 0x10D0A, 0x10D09, 0x10D12, 0x10D07, 0x10D05, 0x10D11, 0x10D13),
      row(0x10D0E, 0x10D10, 0x10D06, 0x10D00, 0x10D01, 0x10D15, 0x10D14)};
  private static final String[] MID = {"-", "/", ":", "\u061B", "(", ")", "$", "&", "@", "\""};
  private static final String[] PUNCT = {"\u06D4", "\u060C", "\u061F", "!", "'"};
  /** The Shift page: the second character of each key, as on the computer's Shift layer. "" = a blank key, which shows
   *  nothing and types nothing. Tone marks show on a dotted circle; Sakin and Nakhon Na without. */
  private static final String[][] S_ROWS = {
      {cp(0x10D22), cp(0x10D17), cp(0x10D25), cp(0x10D0D), cp(0x10D04), cp(0x10D19), "", "", "", ""},
      {cp(0x10D26), "", cp(0x10D0B), "", cp(0x10D1A), cp(0x10D24), "", cp(0x10D08), ""},
      {"", "", "", cp(0x10D27), "", cp(0x10D23), ""}};
  private static final String[][] N_ROWS = {row(0x10D31, 0x10D32, 0x10D33, 0x10D34, 0x10D35, 0x10D36, 0x10D37, 0x10D38, 0x10D39, 0x10D30), MID, PUNCT};
  private static final String[][] Y_ROWS = {
      {"[", "]", "{", "}", "#", "%", "^", "*", "+", "="}, {"_", "\\", "|", "~", "<", ">", "\u20AC", "\u00A3", "\u00A5", "\u2022"}, PUNCT};
  private static final String[][] E_ROWS = {chars("qwertyuiop"), chars("asdfghjkl"), chars("zxcvbnm")};
  private static final String[][] EN_N = {chars("1234567890"), {"-", "/", ":", ";", "(", ")", "$", "&", "@", "\""}, {".", ",", "?", "!", "'"}};
  private static final String[][] EN_Y = {
      {"[", "]", "{", "}", "#", "%", "^", "*", "+", "="}, {"_", "\\", "|", "~", "<", ">", "\u20AC", "\u00A3", "\u00A5", "\u2022"}, {".", ",", "?", "!", "'"}};
  private static final String DIG3 = cps(0x10D31, 0x10D32, 0x10D33);
  private static final String ABC3 = cps(0x10D00, 0x10D01, 0x10D02);
  private static final String SPACE_LABEL = cps(0x10D0C, 0x10D1F, 0x10D07, 0x10D1D, 0x10D25, 0x10D1A, 0x10D12, 0x10D19, 0x10D1D);
  /** One representative emoji per Unicode emoji group, used as the category icons. */
  private static final String[] EMO_ICON = {"\uD83D\uDE00", "\uD83D\uDC4B", "\uD83D\uDC3B", "\uD83C\uDF54", "\uD83D\uDE97", "\u26BD", "\uD83D\uDCA1", "\uD83D\uDD23", "\uD83C\uDFC1"};
  /** The full Unicode emoji list (assets/emoji.txt, Emoji 17.0, 9 groups), filtered to what this phone's emoji font can draw. */
  private static volatile List<List<String[]>> emoGroups;
  private static final Object EMO_LOCK = new Object();
  private void loadEmoji() {
    if (emoGroups != null) return;
    synchronized (EMO_LOCK) {
      if (emoGroups != null) return;
      List<List<String[]>> groups = new ArrayList<>();
      Paint p = new Paint(Paint.ANTI_ALIAS_FLAG);
      try (BufferedReader r = new BufferedReader(new InputStreamReader(getContext().getAssets().open("emoji.txt"), "UTF-8"))) {
        String line; List<String[]> cur = null;
        while ((line = r.readLine()) != null) {
          if (line.startsWith("G\t")) { cur = new ArrayList<>(); groups.add(cur); continue; }
          if (cur == null || line.isEmpty()) continue;
          String[] parts = line.split("\t");
          if (!p.hasGlyph(parts[0])) continue;              // this phone's emoji font cannot draw it
          String[] v = parts.length > 1 ? parts[1].split(" ") : new String[0];
          List<String> e = new ArrayList<>(); e.add(parts[0]);
          for (String t : v) if (p.hasGlyph(t)) e.add(t);
          cur.add(e.toArray(new String[0]));
        }
      } catch (Exception ex) { /* keep what was read */ }
      while (groups.size() < EMO_ICON.length) groups.add(new ArrayList<>());
      emoGroups = groups;
    }
  }

  private static final class Key {
    final int kind; final String text; final float flex; final RectF r = new RectF(); String[] var;
    int gaps; // extra width of this many key gaps (keeps the space bar centred)
    Key(int kind, String text, float flex) { this.kind = kind; this.text = text; this.flex = flex; }
  }

  private Host host;
  private final Handler ui = new Handler(Looper.getMainLooper());
  private final Typeface rs, latin;
  private final Paint fill = new Paint(Paint.ANTI_ALIAS_FLAG), text = new Paint(Paint.ANTI_ALIAS_FLAG), stroke = new Paint(Paint.ANTI_ALIAS_FLAG);
  private final float d;
  private final List<Key> keys = new ArrayList<>();

  // State
  int page = LETTERS;
  private boolean lock, caps, dark, tablet, landscape;
  private long lastShift;
  private String field = "msg", action = "ret";
  private int emoCat = 0;
  private final List<String> recent = new ArrayList<>();
  private float emoScroll, emoMaxScroll, gridTop, gridBottom; private boolean emoScrollMode; private float lastY, downY;
  private android.view.VelocityTracker vt; private float flingV;
  private final Runnable flingRun = new Runnable() { public void run() {
    if (Math.abs(flingV) < d * 20) return;
    emoScroll = Math.max(0, Math.min(emoMaxScroll, emoScroll - flingV / 60f)); flingV *= 0.93f; layoutChanged(); ui.postDelayed(this, 16);
  } };
  private String[] sugg = new String[0];
  // The keys are drawn once into a bitmap; each frame draws the bitmap, the pressed key, the bar and the popup.
  private android.graphics.Bitmap cache; private boolean dirty = true;
  /** Marks the key layout as changed (page, field, size, colours). */
  private void layoutChanged() { dirty = true; invalidate(); }

  // Touch state
  private Key down; private int downId = -1; private float downX;
  private String[] pop; private int popIdx; private final RectF popR = new RectF(); private float popCell;
  private boolean cursorMode; private float cursorX; private long downAt; private boolean spaceHeld;
  private final RectF[] sgR = {new RectF(), new RectF(), new RectF()};
  private int sgDown = -2;
  private final java.util.HashMap<String, Boolean> holdCache = new java.util.HashMap<>();

  private final Runnable holdRun = () -> openHold();
  private final Runnable repeatRun = new Runnable() { public void run() { if (down != null && down.kind == K_DEL) { repeated = true; host.delete(); ui.postDelayed(this, 70); } } };
  // Space bar held still: nothing is typed on release (standard keyboard behaviour).
  private final Runnable spaceRun = () -> { if (down != null && down.kind == K_SPACE) spaceHeld = true; };
  private final Runnable globeRun = () -> { if (down != null && down.kind == K_GLOBE) { down = null; downId = -1; host.globe(true); invalidate(); } };

  KeyboardView(Context c, Host host, Typeface rs) {
    super(c);
    this.host = host; this.rs = rs; this.latin = Typeface.create("sans-serif", Typeface.NORMAL);
    d = c.getResources().getDisplayMetrics().density;
    stroke.setStyle(Paint.Style.STROKE); stroke.setStrokeCap(Paint.Cap.ROUND); stroke.setStrokeJoin(Paint.Join.ROUND);
    text.setTextAlign(Paint.Align.CENTER);
    setHapticFeedbackEnabled(true);
    String saved = c.getSharedPreferences("kb", Context.MODE_PRIVATE).getString("recentEmoji", "");
    for (String e : saved.split("\n")) if (!e.isEmpty()) recent.add(e);
    new Thread(this::loadEmoji).start();
  }
  private void useEmoji(String e) {
    recent.remove(e); recent.add(0, e); while (recent.size() > 32) recent.remove(recent.size() - 1);
    StringBuilder b = new StringBuilder(); for (String r : recent) b.append(r).append('\n');
    getContext().getSharedPreferences("kb", Context.MODE_PRIVATE).edit().putString("recentEmoji", b.toString()).apply();
    host.raw(e);
  }

  // ---- configuration ----
  void configure(String field, String action, boolean dark, boolean tablet, boolean landscape, boolean reset) {
    this.field = field; this.action = action; this.dark = dark; this.tablet = tablet; this.landscape = landscape;
    if (reset) {
      lock = false; caps = false; sugg = new String[0];
      page = "num".equals(field) ? PAD : english() || enMode ? EN : LETTERS;
    }
    resetTouch();
    requestLayout(); layoutChanged();
  }
  /** Forgets any finger, hold menu or cursor mode in progress. Called whenever the keyboard is (re)shown or hidden. */
  void resetTouch() {
    clearTimers();
    down = null; downId = -1; pop = null; popEmoji = false; cursorMode = false; spaceHeld = false; sgDown = -2; repeated = false; emoScrollMode = false; ui.removeCallbacks(flingRun);
    invalidate();
  }
  /** True after the globe key switched a normal text field to the English keys (like Gboard Arabic / English). */
  private boolean enMode;
  /** Bracket keys on the Rohingya pages type the character that looks like the key in right-to-left text, as Android's own Arabic keyboard does. */
  private static String mirror(String s) {
    switch (s) {
      case "(": return ")"; case ")": return "(";
      case "[": return "]"; case "]": return "[";
      case "{": return "}"; case "}": return "{";
      case "<": return ">"; case ">": return "<";
      default: return s;
    }
  }
  private boolean english() { return "pass".equals(field) || "web".equals(field) || "email".equals(field); }
  boolean textField() { return !english() && !"num".equals(field); }
  boolean password() { return "pass".equals(field); }
  /** The Rohingya pages, including numbers, symbols and emoji (not the English pages of web, e-mail and password fields). */
  boolean rohingyaPage() { return page != EN && page != EN_NUM && page != EN_SYM && page != PAD; }

  void setSuggestions(String[] s) { sugg = s == null ? new String[0] : s; invalidate(); }

  /** Called after a key was typed: leaves the one-time Shift page, as on standard keyboards. */
  void afterType() {
    boolean ch = false;
    if (page == SHIFT && !lock) { page = LETTERS; ch = true; }
    if (page == EN && caps) { caps = false; ch = true; }
    if (ch) layoutChanged();
  }
  /** The full stop typed by a double space also ends the Shift page. */
  void afterSpace() { if (page == SHIFT && !lock) { page = LETTERS; layoutChanged(); } }

  // ---- sizes ----
  private float keyH() { return d * (tablet ? (landscape ? 52 : 58) : (landscape ? 38 : 46)); }
  private float gapV() { return d * (landscape ? 7 : 10); }
  private float barH() { return d * (landscape ? 32 : 36); }
  private float fontScale() { return tablet ? 1.2f : 1f; }

  @Override protected void onMeasure(int w, int h) {
    int width = MeasureSpec.getSize(w);
    // Bottom margin under the last row lifts the keys clear of the navigation bar, like Gboard.
    float height = barH() + d * 8 + keyH() * 4 + gapV() * 3 + d * (landscape ? 10 : 18);
    setMeasuredDimension(width, Math.round(height));
  }

  // ---- layout ----
  private void build() {
    keys.clear();
    float W = getWidth(), padX = d * (tablet ? 8 : 3), gapH = d * (tablet ? 8 : 5);
    float top = barH() + d * 8, kh = keyH(), gv = gapV();
    List<List<Key>> rows = new ArrayList<>();
    if (page == EMOJI) { buildEmoji(W, top); return; }
    if (page == PAD) {
      String[][] p = {{"1", "2", "3", "-"}, {"4", "5", "6", ","}, {"7", "8", "9", "\u0008"}, {"+", "0", ".", "\n"}};
      for (String[] r : p) {
        List<Key> l = new ArrayList<>();
        for (String s : r) l.add(s.equals("\u0008") ? new Key(K_DEL, "", 1) : s.equals("\n") ? new Key(K_RET, "", 1) : new Key(CH, s, 1));
        rows.add(l);
      }
    } else {
      String[][] t = page == LETTERS ? L_ROWS : page == SHIFT ? S_ROWS : page == NUM ? N_ROWS : page == SYM ? Y_ROWS
          : page == EN ? E_ROWS : page == EN_NUM ? EN_N : EN_Y;
      for (int ri = 0; ri < 3; ri++) {
        List<Key> l = new ArrayList<>();
        if (ri == 2) {
          if (page == LETTERS) l.add(new Key(K_SHIFT, "", 1.5f));
          else if (page == SHIFT) l.add(new Key(K_ABC, "shiftOn", 1.5f));
          else if (page == EN) l.add(new Key(K_ENSH, "", 1.5f));
          else if (page == NUM) l.add(new Key(K_SYM, "#+=", 1.5f));
          else if (page == SYM) l.add(new Key(K_NUM, DIG3, 1.5f));
          else if (page == EN_NUM) l.add(new Key(K_SYM, "#+=", 1.5f));
          else l.add(new Key(K_ENNUM, "?123", 1.5f));
        }
        // Row 3 of the numbers and symbols pages: five signs of 1.4 keys between the two 1.5 keys (10 units in all).
        float cw = (ri == 2 && page != LETTERS && page != SHIFT && page != EN) ? 1.4f : 1f;
        for (String s : t[ri]) {
          String o = (page == EN && caps) ? s.toUpperCase() : s;
          l.add(s.isEmpty() ? new Key(K_BLANK, "", 1) : new Key(CH, o, cw));
        }
        if (ri == 2) l.add(new Key(K_DEL, "", 1.5f));
        rows.add(l);
      }
      List<Key> b = new ArrayList<>();
      boolean numPage = page == NUM || page == SYM || page == EN_NUM || page == EN_SYM;
      boolean en = page == EN || page == EN_NUM || page == EN_SYM;
      // The globe key is always present: it switches to the next keyboard (tap) or opens the keyboard picker (hold).
      if (en) {
        b.add(numPage ? new Key(K_ABC, "ABC", 1.5f) : new Key(K_ENNUM, "?123", 1.5f));
        boolean plain = !"web".equals(field) && !"email".equals(field);
        if (!plain) b.add(new Key(K_GLOBE, "", 1f)); else if (!password()) b.add(new Key(K_EMOJI, "", 1f));
        if ("web".equals(field)) { b.add(new Key(CH, ".", 1)); b.add(new Key(CH, "/", 1)); b.add(new Key(CH, ".com", 1.8f)); }
        else if ("email".equals(field)) { b.add(new Key(K_SPACE, "English", 3f)); b.add(new Key(CH, "@", 1)); b.add(new Key(CH, ".", 1)); }
        else { b.add(new Key(K_SPACE, "English", password() ? 6f : 5f)); b.add(new Key(K_GLOBE, "", 1f)); b.add(new Key(K_RET, "", 1.5f)); }
        if ("web".equals(field) || "email".equals(field)) b.add(new Key(K_RET, "", 1.5f));
      } else {
        // The space bar is exactly in the centre: 123 and emoji on its left,
        // globe and return on its right, all four keys the same width.
        b.add(numPage ? new Key(K_ABC, ABC3, 1.5f) : new Key(K_NUM, DIG3, 1.5f));
        b.add(new Key(K_EMOJI, "", 1f));
        // Letters pages: comma left of the space bar and full stop right of it, like Gboard Arabic and Urdu.
        // The space bar stays exactly in the centre.
        boolean letters = page == LETTERS || page == SHIFT;
        if (letters) b.add(new Key(CH, "\u060C", 1.0f));
        b.add(new Key(K_SPACE, SPACE_LABEL, letters ? 3.0f : 5.0f));
        if (letters) b.add(new Key(CH, "\u06D4", 1.0f));
        b.add(new Key(K_GLOBE, "", 1f));
        b.add(new Key(K_RET, "", 1.5f));
      }
      rows.add(b);
    }
    float y = top;
    for (List<Key> l : rows) {
      // One 10-unit grid for every row, like Gboard: a key of w units is w units wide minus one gap, so key edges line
      // up from row to row; a shorter row (the 9 keys of row 2) is centred with half a key on each side.
      float sum = 0; for (Key k : l) sum += k.flex;
      float units = Math.max(10f, sum), unit = (W - 2 * padX + gapH) / units, x = padX + (units - sum) * unit / 2f;
      for (Key k : l) { float w = unit * k.flex - gapH; k.r.set(x, y, x + w, y + kh); x += w + gapH; keys.add(k); }
      y += kh + gv;
    }
  }

  private void buildEmoji(float W, float top) {
    loadEmoji();
    List<String[]> list;
    if (emoCat < 0) { list = new ArrayList<>(); for (String e : recent) list.add(new String[]{e}); } else list = emoGroups.get(Math.min(emoCat, emoGroups.size() - 1));
    int cols = tablet ? 12 : 8; float cw = (W - d * 8) / cols, ch = d * 42;
    float gridH = keyH() * 3 + gapV() * 3;
    int rowsTotal = (list.size() + cols - 1) / cols;
    emoMaxScroll = Math.max(0, rowsTotal * ch - gridH);
    emoScroll = Math.max(0, Math.min(emoScroll, emoMaxScroll));
    gridTop = top; gridBottom = top + gridH;
    for (int row = (int) (emoScroll / ch); row < rowsTotal && row * ch - emoScroll < gridH; row++) {
      for (int col = 0; col < cols; col++) {
        int i = row * cols + col; if (i >= list.size()) break;
        Key k = new Key(K_EMO_CH, list.get(i)[0], 1); k.var = list.get(i);
        float x = d * 4 + col * cw, y = top + row * ch - emoScroll;
        k.r.set(x, y, x + cw, y + ch); keys.add(k);
      }
    }
    float by = top + gridH, bw = (W - d * 8) / (EMO_ICON.length + 4), x = d * 4;
    Key ab = new Key(K_ABC, ABC3, 1); ab.r.set(x, by, x + bw * 1.5f, by + keyH()); keys.add(ab); x += bw * 1.5f;
    Key gl = new Key(K_GLOBE, "", 1); gl.r.set(x, by, x + bw, by + keyH()); keys.add(gl); x += bw;
    Key rc = new Key(K_EMCAT, "-1", 1); rc.r.set(x, by, x + bw, by + keyH()); keys.add(rc); x += bw;
    for (int i = 0; i < EMO_ICON.length; i++) { Key k = new Key(K_EMCAT, String.valueOf(i), 1); k.r.set(x, by, x + bw, by + keyH()); keys.add(k); x += bw; }
    Key dl = new Key(K_DEL, "", 1); dl.r.set(x, by, W - d * 4, by + keyH()); keys.add(dl);
  }

  // ---- drawing ----
  private int bg() { return dark ? 0xFF2B2B2D : 0xFFE2E3E7; }
  private int keyBg(Key k, boolean pressed) {
    if (k.kind == K_RET && goAction()) return pressed ? 0xFF0062CC : (dark ? 0xFF0A84FF : 0xFF007AFF);
    if (k.kind == K_EMO_CH || k.kind == K_EMCAT) return pressed ? (dark ? 0x33FFFFFF : 0x1F000000) : 0;
    boolean fn = k.kind != CH && k.kind != K_SPACE && k.kind != K_BLANK;
    if (dark) return pressed ? 0xFF8E8E93 : fn ? 0xFF464649 : 0xFF6B6B6E;
    return pressed ? 0xFFC4C6CC : fn ? 0xFFABB0BC : 0xFFFFFFFF;
  }
  private int ink() { return dark ? 0xFFFFFFFF : 0xFF000000; }
  /** Icons and labels on the grey function keys: a softer grey like Gboard and the system keyboard, not pure black/white. */
  private int fnInk() { return dark ? 0xFFE3E3E8 : 0xFF44474F; }
  private boolean goAction() { return "search".equals(action) || "go".equals(action) || "send".equals(action) || "done".equals(action) || ("num".equals(field) && "ret".equals(action)) || "pass".equals(field) && "ret".equals(action); }

  @Override protected void onSizeChanged(int w, int h, int ow, int oh) { super.onSizeChanged(w, h, ow, oh); dirty = true; }

  @Override protected void onDraw(Canvas c) {
    int W = getWidth(), H = getHeight();
    if (W <= 0 || H <= 0) return;
    if (dirty || cache == null || cache.getWidth() != W || cache.getHeight() != H) {
      build();
      if (cache == null || cache.getWidth() != W || cache.getHeight() != H) { if (cache != null) cache.recycle(); cache = android.graphics.Bitmap.createBitmap(W, H, android.graphics.Bitmap.Config.ARGB_8888); }
      Canvas k = new Canvas(cache);
      k.drawColor(bg());
      if (page == EMOJI) { k.save(); k.clipRect(0, gridTop, W, gridBottom); for (Key key : keys) if (key.kind == K_EMO_CH) drawKey(k, key, false, true); k.restore(); for (Key key : keys) if (key.kind != K_EMO_CH) drawKey(k, key, false, true); }
      else for (Key key : keys) drawKey(k, key, false, true);
      dirty = false;
    }
    c.drawBitmap(cache, 0, 0, null);
    // Every key keeps its label at all times, also while the finger slides on the space bar to move the cursor.
    if (down != null && pop == null && !emoScrollMode) { if (down.kind == K_EMO_CH) { c.save(); c.clipRect(0, gridTop, W, gridBottom); drawKey(c, down, true, true); c.restore(); } else drawKey(c, down, true, true); }
    // Release fade: the key returns to its colour over 90 ms instead of jumping back (smooth feel).
    if (fadeKey != null && fadeKey != down) {
      long t = android.os.SystemClock.uptimeMillis() - fadeAt;
      if (t < 90) {
        int a = (int) (255 * (1f - t / 90f));
        c.saveLayerAlpha(fadeKey.r.left - d * 2, fadeKey.r.top - d * 2, fadeKey.r.right + d * 2, fadeKey.r.bottom + d * 3, a);
        drawKey(c, fadeKey, true, true); c.restore(); postInvalidateOnAnimation();
      } else fadeKey = null;
    }
    drawBar(c);
    if (down != null && pop == null && !cursorMode && !emoScrollMode && down.kind == CH && page != EMOJI && !password()) drawPreview(c, down);
    if (pop != null) drawPop(c);
  }

  private Key fadeKey; private long fadeAt;
  /** Key preview above the pressed letter, as on the standard keyboards, so the finger never hides the letter. */
  private void drawPreview(Canvas c, Key k) {
    float w = k.r.width(), h = k.r.height(), ex = Math.max(d * 6, w * 0.18f);
    float top = Math.max(d * 2, k.r.top - h * 1.15f), bottom = k.r.top - d * 3;
    if (bottom - top < h * 0.7f) return;            // no room (should not happen): keep the plain pressed key
    float l = Math.max(d * 2, k.r.left - ex), r = Math.min(getWidth() - d * 2, k.r.right + ex);
    fill.setColor(dark ? 0x66000000 : 0x33000000); c.drawRoundRect(l, top + d * 1.5f, r, bottom + d * 1.5f, d * 10, d * 10, fill);
    fill.setColor(dark ? 0xFF6B6B6E : 0xFFFFFFFF); c.drawRoundRect(l, top, r, bottom, d * 10, d * 10, fill);
    boolean latinKey = page == EN || page == EN_NUM || page == EN_SYM || page == PAD || k.text.codePointAt(0) < 0x0600;
    String s = k.text;
    if (Character.getType(s.codePointAt(0)) == Character.NON_SPACING_MARK) s = "\u25CC" + s;
    float size = (latinKey ? 30 : 34) * fontScale(); if (s.length() > 3 && latinKey) size = 22 * fontScale();
    label(c, s, (l + r) / 2, (top + bottom) / 2, size, latinKey ? latin : rs, ink());
  }

  /** Draws one key: its shadow and face, then the label when `withLabel`. */
  private void drawKey(Canvas c, Key k, boolean pressed, boolean withLabel) {
    float rad = d * 8.5f;
    int b = keyBg(k, pressed);
    if (b != 0) {
      if (k.kind != K_EMO_CH && k.kind != K_EMCAT) {
        fill.setColor(dark ? 0xFF000000 : 0x4D000000);
        c.drawRoundRect(k.r.left, k.r.top + d, k.r.right, k.r.bottom + d, rad, rad, fill);
      }
      fill.setColor(b); c.drawRoundRect(k.r, rad, rad, fill);
    } else if (pressed) { fill.setColor(bg()); c.drawRect(k.r, fill); }
    if (withLabel) drawLabel(c, k);
  }

  private void drawLabel(Canvas c, Key k) {
    float cx = k.r.centerX(), cy = k.r.centerY(), fs = fontScale();
    int col = ink();
    switch (k.kind) { case K_SHIFT: case K_ENSH: case K_ABC: case K_NUM: case K_SYM: case K_ENNUM: case K_DEL: case K_EMOJI: case K_GLOBE: col = fnInk(); break; default: break; }
    if (k.kind == K_RET && goAction()) col = 0xFFFFFFFF;
    switch (k.kind) {
      case K_SHIFT: case K_ENSH: drawShift(c, cx, cy, k.kind == K_ENSH && caps, col); return;
      case K_ABC:
        if ("shiftOn".equals(k.text)) { drawShift(c, cx, cy - (lock ? d * 4 : 0), true, col); if (lock) label(c, "lock", cx, cy + d * 13, 9 * fs, latin, col); return; }
        label(c, k.text, cx, cy, (k.text.equals("ABC") ? 16 : 20) * fs, k.text.equals("ABC") ? latin : rs, col); return;
      case K_NUM: label(c, cps(0x061F) + k.text, cx, cy, 19 * fs, rs, col); return;
      case K_SYM: case K_ENNUM: label(c, k.text, cx, cy, 16 * fs, latin, col); return;
      case K_DEL: drawDel(c, cx, cy, col); return;
      case K_EMOJI: drawFace(c, cx, cy, col); return;
      case K_GLOBE: drawGlobe(c, cx, cy, col); return;
      case K_RET: drawRet(c, cx, cy, col); return;
      case K_SPACE: {
        Typeface tf = k.text.equals("English") ? latin : rs; float sp = (k.text.equals("English") ? 15 : 17) * fs;
        // The label always fits inside the space bar (it is narrower on the letters page, next to the comma and full stop keys).
        text.setTypeface(tf == null ? Typeface.DEFAULT : tf); text.setTextSize(sp * d);
        float tw = text.measureText(k.text), room = k.r.width() * 0.84f;
        if (tw > room && tw > 0) sp *= room / tw;
        label(c, k.text, cx, cy, sp, tf, dark ? 0xFFD1D1D6 : 0xFF8E8E93); return;
      }
      case K_EMCAT: {
        int i = Integer.parseInt(k.text);
        if (i == emoCat) { fill.setColor(dark ? 0x33FFFFFF : 0x1F000000); c.drawRoundRect(k.r.left + d * 2, k.r.top + d * 4, k.r.right - d * 2, k.r.bottom - d * 4, d * 8, d * 8, fill); }
        if (i < 0) drawClock(c, cx, cy, col); else label(c, EMO_ICON[i], cx, cy, (tablet ? 18 : 15) * fs, null, col);
        return;
      }
      case K_EMO_CH: label(c, k.text, cx, cy, 27 * fs, null, col); return;
      case K_BLANK: return; // a Shift key with no second character shows nothing
      default: {
        boolean latinKey = page == EN || page == EN_NUM || page == EN_SYM || page == PAD || k.text.codePointAt(0) < 0x0600;
        String s = k.text;
        if (Character.getType(s.codePointAt(0)) == Character.NON_SPACING_MARK) s = "\u25CC" + s;
        float size = page == PAD ? 26 : latinKey ? 22 : 25;
        if (s.length() > 3 && latinKey) size = 17;
        label(c, s, cx, cy, size * fs, latinKey ? latin : rs, col);
        // No hints on the keys, like Gboard, Samsung and Apple by default.
      }
    }
  }

  /** Hold hint: a small grey letter in the top-right corner of the two keys whose hold gives a different letter:
   *  Wa (Kinna Wa) and Ya (Kinna Ya); Nakhon Na is on the Shift page. No other key has a hint. */
  private final Paint hintP = new Paint(Paint.ANTI_ALIAS_FLAG);
  private final java.util.HashMap<String, String> hintCache = new java.util.HashMap<>();
  private final android.graphics.Rect hintB = new android.graphics.Rect();
  static String hintFor(int cp) {
    switch (cp) {
      case 0x10D16: return new String(Character.toChars(0x10D17));
      case 0x10D18: return new String(Character.toChars(0x10D19));
      case 0x10D00: return "";
    }
    return "";
  }
  private void drawHint(Canvas c, Key k, float fs) {
    if (k.text.isEmpty()) return;
    String h = hintCache.get(k.text);
    if (h == null) { h = k.text.codePointCount(0, k.text.length()) == 1 && hasHold(k.text) ? hintFor(k.text.codePointAt(0)) : ""; hintCache.put(k.text, h); }
    if (h.isEmpty()) return;
    boolean mark = h.charAt(0) == '\u00A0';
    // Every hint is drawn at the same visible size, whatever the natural size of its glyph (Kinna Ya and Nakhon Na
    // are small letters, Kinna Wa a large one): the ink is measured and scaled to a fixed box, then placed in the corner.
    hintP.setTypeface(rs); hintP.setTextAlign(Paint.Align.LEFT); hintP.setTextSize(100f);
    hintP.getTextBounds(h, 0, h.length(), hintB);
    if (hintB.isEmpty()) return;
    float target = d * fs * (mark ? 8f : 11f);
    float sc = target / Math.max(hintB.width(), hintB.height() * 1.15f);
    hintP.setTextSize(100f * sc);
    hintP.getTextBounds(h, 0, h.length(), hintB);
    hintP.setColor(dark ? 0xFFC8C8CE : 0xFF6E6E74);
    float inset = d * 4f;
    c.drawText(h, k.r.right - inset - hintB.right, k.r.top + inset - hintB.top, hintP);
  }

  private void label(Canvas c, String s, float cx, float cy, float sp, Typeface tf, int col) {
    text.setTypeface(tf == null ? Typeface.DEFAULT : tf); text.setColor(col); text.setTextSize(sp * d);
    Paint.FontMetrics m = text.getFontMetrics();
    c.drawText(s, cx, cy - (m.ascent + m.descent) / 2, text);
  }

  private void drawBar(Canvas c) {
    float h = barH(), W = getWidth();
    if (sugg.length == 0) { for (RectF r : sgR) r.setEmpty(); return; }
    float w = W / 3f;
    for (int i = 0; i < 3; i++) {
      RectF r = sgR[i]; float x = W - (i + 1) * w; r.set(x, 0, x + w, h);  // first suggestion on the right
      if (i < sugg.length) {
        if (sgDown == i) { fill.setColor(dark ? 0x33FFFFFF : 0x14000000); c.drawRoundRect(r.left + d * 2, d * 3, r.right - d * 2, h - d * 3, d * 8, d * 8, fill); }
        String s = sugg[i]; text.setTypeface(rs); text.setTextSize(19 * d * fontScale());
        while (s.length() > 2 && text.measureText(s) > w - d * 12) s = s.substring(0, s.offsetByCodePoints(s.length(), -1));
        label(c, s, r.centerX(), h / 2 + d, 19 * fontScale(), rs, ink());
      } else r.setEmpty();
      if (i > 0) { fill.setColor(dark ? 0xFF555555 : 0xFFA9ADB5); c.drawRect(x + w - d * 0.5f, d * 10, x + w + d * 0.5f, h - d * 8, fill); }
    }
  }

  private void drawPop(Canvas c) {
    fill.setColor(dark ? 0x55000000 : 0x26000000); c.drawRoundRect(popR.left, popR.top + d * 2, popR.right, popR.bottom + d * 2, d * 18, d * 18, fill);
    fill.setColor(dark ? 0xFF636366 : 0xFFFFFFFF); c.drawRoundRect(popR, d * 18, d * 18, fill);
    boolean rv = popRtl;
    for (int i = 0; i < pop.length; i++) {
      float x = rv ? popR.right - d * 8 - (i + 1) * popCell : popR.left + d * 8 + i * popCell;
      RectF r = new RectF(x, popR.top + d * 6, x + popCell, popR.bottom - d * 6);
      if (i == popIdx) { fill.setColor(dark ? 0xFF8E8E93 : 0xFFE5E6EA); c.drawRoundRect(r, d * 10, d * 10, fill); }
      String s = pop[i];
      if (Character.getType(s.codePointAt(0)) == Character.NON_SPACING_MARK) s = "\u25CC" + s;
      boolean lat = s.codePointAt(0) < 0x0600;
      label(c, s, r.centerX(), r.centerY(), (lat ? 22 : 25) * fontScale(), lat ? latin : rs, ink());
    }
  }
  private boolean popRtl, popEmoji;

  // ---- icons (drawn from the same shapes as the design) ----
  private void drawShift(Canvas c, float cx, float cy, boolean on, int col) {
    float u = d * (tablet ? 1.15f : 0.95f); Path p = new Path();
    p.moveTo(cx, cy - 8.5f * u); p.lineTo(cx - 9 * u, cy + 1 * u); p.lineTo(cx - 4 * u, cy + 1 * u); p.lineTo(cx - 4 * u, cy + 8 * u);
    p.lineTo(cx + 4 * u, cy + 8 * u); p.lineTo(cx + 4 * u, cy + 1 * u); p.lineTo(cx + 9 * u, cy + 1 * u); p.close();
    if (on) { fill.setColor(col); c.drawPath(p, fill); }
    stroke.setColor(col); stroke.setStrokeWidth(1.6f * d); c.drawPath(p, stroke);
  }
  private void drawDel(Canvas c, float cx, float cy, int col) {
    float u = d * (tablet ? 1.15f : 0.95f); Path p = new Path();
    p.moveTo(cx - 5 * u, cy - 8 * u); p.lineTo(cx + 11 * u, cy - 8 * u); p.lineTo(cx + 11 * u, cy + 8 * u); p.lineTo(cx - 5 * u, cy + 8 * u); p.lineTo(cx - 12.5f * u, cy); p.close();
    stroke.setColor(col); stroke.setStrokeWidth(1.6f * d); c.drawPath(p, stroke);
    c.drawLine(cx - 1 * u, cy - 4 * u, cx + 7 * u, cy + 4 * u, stroke); c.drawLine(cx + 7 * u, cy - 4 * u, cx - 1 * u, cy + 4 * u, stroke);
  }
  private void drawFace(Canvas c, float cx, float cy, int col) {
    float u = d * (tablet ? 1.15f : 0.95f);
    stroke.setColor(col); stroke.setStrokeWidth(1.5f * d); c.drawCircle(cx, cy, 9.2f * u, stroke);
    fill.setColor(col); c.drawCircle(cx - 3 * u, cy - 2 * u, 1.1f * u, fill); c.drawCircle(cx + 3 * u, cy - 2 * u, 1.1f * u, fill);
    Path p = new Path(); p.moveTo(cx - 3.8f * u, cy + 2.2f * u); p.quadTo(cx, cy + 6.5f * u, cx + 3.8f * u, cy + 2.2f * u); c.drawPath(p, stroke);
  }
  /** Globe key icon: thin outline globe drawn with the same stroke, colour and size as the Shift and Delete icons
   *  (circle, one meridian ellipse and two parallels, the same shape as the Android system globe). */
  private void drawGlobe(Canvas c, float cx, float cy, int col) {
    float u = d * (tablet ? 1.15f : 0.95f), r = 9.2f * u;
    stroke.setColor(col); stroke.setStrokeWidth(1.6f * d);
    c.drawCircle(cx, cy, r, stroke);
    c.drawOval(new RectF(cx - 0.42f * r, cy - r, cx + 0.42f * r, cy + r), stroke);
    float y = 0.3f * r, x = (float) Math.sqrt(r * r - y * y);
    c.drawLine(cx - x, cy - y, cx + x, cy - y, stroke);
    c.drawLine(cx - x, cy + y, cx + x, cy + y, stroke);
  }

  private void drawClock(Canvas c, float cx, float cy, int col) {
    float u = d; stroke.setColor(col); stroke.setStrokeWidth(1.5f * d); c.drawCircle(cx, cy, 8 * u, stroke);
    c.drawLine(cx, cy, cx, cy - 5 * u, stroke); c.drawLine(cx, cy, cx + 3.5f * u, cy + 2 * u, stroke);
  }
  private void drawRet(Canvas c, float cx, float cy, int col) {
    float u = d * (tablet ? 1.15f : 0.95f); stroke.setColor(col); stroke.setStrokeWidth(1.8f * d); Path p = new Path();
    String a = "num".equals(field) || "pass".equals(field) ? ("ret".equals(action) ? "done" : action) : action;
    switch (a) {
      case "search": c.drawCircle(cx - 2 * u, cy - 2 * u, 6.5f * u, stroke); c.drawLine(cx + 3 * u, cy + 3 * u, cx + 9 * u, cy + 9 * u, stroke); return;
      case "go": case "send": p.moveTo(cx - 9 * u, cy); p.lineTo(cx + 8 * u, cy); p.moveTo(cx + 2 * u, cy - 6 * u); p.lineTo(cx + 8 * u, cy); p.lineTo(cx + 2 * u, cy + 6 * u); break;
      case "next": p.moveTo(cx - 10 * u, cy); p.lineTo(cx + 5 * u, cy); p.moveTo(cx, cy - 5 * u); p.lineTo(cx + 5 * u, cy); p.lineTo(cx, cy + 5 * u); p.moveTo(cx + 9 * u, cy - 6 * u); p.lineTo(cx + 9 * u, cy + 6 * u); break;
      case "done": p.moveTo(cx - 8 * u, cy + 0.5f * u); p.lineTo(cx - 3 * u, cy + 5.5f * u); p.lineTo(cx + 8 * u, cy - 5.5f * u); break;
      default: p.moveTo(cx + 9 * u, cy - 7 * u); p.lineTo(cx + 9 * u, cy - 1 * u); p.quadTo(cx + 9 * u, cy + 2 * u, cx + 6 * u, cy + 2 * u); p.lineTo(cx - 9 * u, cy + 2 * u);
        p.moveTo(cx - 4 * u, cy - 3 * u); p.lineTo(cx - 9 * u, cy + 2 * u); p.lineTo(cx - 4 * u, cy + 7 * u);
    }
    c.drawPath(p, stroke);
  }

  // ---- touch ----
  private Key keyAt(float x, float y) {
    Key best = null; float bd = Float.MAX_VALUE;
    for (Key k : keys) {
      if (k.r.contains(x, y)) return k;
      // Gaps between keys belong to the nearest key, as on standard keyboards.
      if (y >= k.r.top - gapV() / 2 - 1 && y <= k.r.bottom + gapV() / 2 + 1) {
        float dx = x < k.r.left ? k.r.left - x : x > k.r.right ? x - k.r.right : 0;
        if (dx < bd) { bd = dx; best = k; }
      }
    }
    return bd < d * 12 ? best : null;
  }

  @Override public boolean onTouchEvent(MotionEvent e) {
    int a = e.getActionMasked();
    if (a == MotionEvent.ACTION_DOWN || a == MotionEvent.ACTION_POINTER_DOWN) {
      int i = e.getActionIndex(); float x = e.getX(i), y = e.getY(i);
      if (cursorMode) { cursorMode = false; down = null; }                 // a new finger always ends cursor mode
      if (down != null && pop == null && !(down.kind == K_SPACE && spaceHeld)) fire(down);   // fast two-finger typing: finish the first key now
      else if (down != null) return true;
      clearTimers(); spaceHeld = false;
      if (y < barH()) { barDown(x, y); downId = e.getPointerId(i); down = null; return true; }
      Key k = keyAt(x, y); down = k; downId = e.getPointerId(i); downX = x; downY = lastY = y; downAt = SystemClock.uptimeMillis();
      ui.removeCallbacks(flingRun); flingV = 0; emoScrollMode = false;
      if (page == EMOJI && y >= gridTop && y < gridBottom) { if (vt == null) vt = android.view.VelocityTracker.obtain(); vt.clear(); vt.addMovement(e); }
      if (k == null) return true;
      host.tap();
      if (k.kind == CH && page != EMOJI && page != EN && page != PAD && hasHold(k.text)) ui.postDelayed(holdRun, 380);
      if (k.kind == K_EMO_CH && k.var != null && k.var.length > 1) ui.postDelayed(holdRun, 380);
      if (k.kind == K_DEL) ui.postDelayed(repeatRun, 450);
      if (k.kind == K_SPACE) ui.postDelayed(spaceRun, 380);
      if (k.kind == K_GLOBE) ui.postDelayed(globeRun, 450);
      invalidate(); return true;
    }
    if (a == MotionEvent.ACTION_MOVE) {
      int i = e.findPointerIndex(downId); if (i < 0) return true;
      float x = e.getX(i), y = e.getY(i);
      if (page == EMOJI && pop == null && downY >= gridTop && downY < gridBottom && !(down != null && down.kind != K_EMO_CH)) {
        if (vt != null) vt.addMovement(e);
        if (!emoScrollMode && Math.abs(y - downY) > d * 8) { emoScrollMode = true; clearTimers(); }
        if (emoScrollMode) { emoScroll = Math.max(0, Math.min(emoMaxScroll, emoScroll - (y - lastY))); layoutChanged(); }
        lastY = y; return true;
      }
      if (!cursorMode && down != null && down.kind == K_SPACE && Math.abs(x - downX) > d * 10) {
        // Sliding on the space bar moves the cursor, as on the standard keyboards. The labels stay visible.
        cursorMode = true; cursorX = downX; clearTimers(); host.tap();
      }
      if (cursorMode) {
        float step = d * 9;
        while (x - cursorX > step) { host.cursor(1); cursorX += step; }
        while (cursorX - x > step) { host.cursor(-1); cursorX -= step; }
      } else if (pop != null) {
        int n = pop.length; float rel = popRtl ? (popR.right - d * 8 - x) : (x - popR.left - d * 8);
        int idx = (int) Math.floor(rel / popCell); idx = Math.max(0, Math.min(n - 1, idx));
        if (idx != popIdx) { popIdx = idx; invalidate(); }
      }
      return true;
    }
    if (a == MotionEvent.ACTION_UP || a == MotionEvent.ACTION_POINTER_UP || a == MotionEvent.ACTION_CANCEL) {
      if (down != null && down.kind != K_EMO_CH) { fadeKey = down; fadeAt = android.os.SystemClock.uptimeMillis(); }
      int i = e.getActionIndex();
      if (a != MotionEvent.ACTION_CANCEL && e.getPointerId(i) != downId) return true;
      boolean cancel = a == MotionEvent.ACTION_CANCEL;
      float x = e.getX(i), y = e.getY(i);
      clearTimers();
      if (sgDown != -2) { int s = sgDown; sgDown = -2; if (!cancel) barUp(s, x, y); invalidate(); downId = -1; return true; }
      Key k = down; down = null; downId = -1;
      boolean held = spaceHeld; spaceHeld = false;
      if (cursorMode) { cursorMode = false; invalidate(); return true; }      // a slide types nothing
      if (emoScrollMode) { emoScrollMode = false; if (vt != null && !cancel) { vt.addMovement(e); vt.computeCurrentVelocity(1000); flingV = vt.getYVelocity(); ui.post(flingRun); } invalidate(); return true; }
      if (pop != null) { String s = pop[popIdx]; boolean em = popEmoji; pop = null; popEmoji = false; invalidate(); if (!cancel) { if (em) useEmoji(s); else host.type(s); } return true; }
      if (k != null && k.kind == K_SPACE && held) { invalidate(); return true; } // held still: nothing
      if (k != null && !cancel && !(k.kind == K_DEL && repeated)) fire(k);
      repeated = false; invalidate(); return true;
    }
    return true;
  }
  private boolean repeated;

  private void clearTimers() { ui.removeCallbacks(holdRun); ui.removeCallbacks(repeatRun); ui.removeCallbacks(spaceRun); ui.removeCallbacks(globeRun); }

  private void barDown(float x, float y) {
    sgDown = -1;
    for (int j = 0; j < sgR.length; j++) if (sgR[j].contains(x, y) && j < sugg.length) { sgDown = j; host.tap(); invalidate(); return; }
  }
  private void barUp(int s, float x, float y) {
    if (s >= 0 && s < sugg.length && sgR[s].contains(x, y)) host.suggestion(sugg[s]);
  }

  private boolean hasHold(String s) { Boolean h = holdCache.get(s); if (h == null) { h = Engine.split(Engine.hold(s)).length > 0; holdCache.put(s, h); } return h; }

  private void openHold() {
    Key k = down; if (k == null) return;
    String[] o = k.kind == K_EMO_CH ? k.var : Engine.split(Engine.hold(k.text)); if (o == null || o.length == 0) return;
    popEmoji = k.kind == K_EMO_CH;
    pop = o; popIdx = 0;
    popCell = Math.max(k.r.width(), d * 41);
    float w = popCell * o.length + d * 16, h = d * 57;
    popRtl = k.r.centerX() > getWidth() / 2f;
    float left = popRtl ? k.r.centerX() + popCell / 2 + d * 8 - w : k.r.centerX() - popCell / 2 - d * 8;
    left = Math.max(d * 2, Math.min(getWidth() - w - d * 2, left));
    float top = Math.max(d * 2, k.r.top - h - d * 3);
    popR.set(left, top, left + w, top + h);
    host.tap(); invalidate();
  }

  private void fire(Key k) {
    switch (k.kind) {
      case CH: host.type(rohingyaPage() ? mirror(k.text) : k.text); break;
      case K_EMO_CH: useEmoji(k.text); break;
      case K_BLANK: if (page == SHIFT && !lock) page = LETTERS; break; // types nothing; Shift ends as after any key
      case K_SPACE: host.type(" "); break;
      case K_DEL: host.delete(); break;
      case K_RET: host.enter(); break;
      case K_SHIFT: lock = false; page = SHIFT; lastShift = SystemClock.uptimeMillis(); break;
      case K_ABC:
        if (page == SHIFT && !lock && SystemClock.uptimeMillis() - lastShift < 350) { lock = true; break; }
        lock = false; page = english() || enMode || page == EN_NUM || page == EN_SYM ? EN : LETTERS; break;
      case K_NUM: lock = false; page = NUM; break;
      case K_SYM: page = (page == EN_NUM) ? EN_SYM : SYM; break;
      case K_ENNUM: page = EN_NUM; break;
      case K_ENSH: caps = !caps; break;
      case K_EMOJI: page = EMOJI; emoScroll = 0; if (emoCat == 0 && !recent.isEmpty()) emoCat = -1; break;
      case K_EMCAT: emoCat = Integer.parseInt(k.text); emoScroll = 0; break;
      case K_GLOBE:
        // Tap: Rohingya and English keys in turn, like Gboard Arabic / English. Fields that need English (password,
        // e-mail, web address) keep the English keys, so there the tap goes to the next keyboard of the phone.
        // Hold (globeRun): the phone's keyboard list.
        if (english() || page == PAD) { host.globe(false); break; }
        enMode = rohingyaPage(); lock = false; caps = false; page = enMode ? EN : LETTERS; break;
    }
    // Only a page or state change redraws the key bitmap; a typed letter never does.
    if (k.kind != CH && k.kind != K_SPACE && k.kind != K_DEL && k.kind != K_RET && k.kind != K_EMO_CH && k.kind != K_GLOBE) dirty = true;
    invalidate();
  }

  @Override protected void onDetachedFromWindow() { resetTouch(); super.onDetachedFromWindow(); }
  @Override protected void onWindowVisibilityChanged(int v) { super.onWindowVisibilityChanged(v); if (v != VISIBLE) resetTouch(); }
}
