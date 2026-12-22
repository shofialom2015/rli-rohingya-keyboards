package com.shofialom.rohingyakeyboard;

import android.app.Activity;
import android.os.Build;
import android.view.View;
import android.view.WindowInsets;
import android.widget.LinearLayout;
import android.content.Context;
import android.content.Intent;
import android.os.Bundle;
import android.provider.Settings;
import android.view.inputmethod.InputMethodInfo;
import android.view.inputmethod.InputMethodManager;
import android.webkit.JavascriptInterface;
import android.webkit.WebSettings;
import android.webkit.WebView;
import android.webkit.WebViewClient;

/**
 * The application screen: three steps (enable, select, test) and the pages
 * Manual, Privacy, Terms and About. The screens are a local file inside the
 * application. The screens load no network content; the only connection of the
 * application is the anonymous statistics message (Stats.java).
 */
public class SetupActivity extends Activity {
  private WebView web;

  @Override protected void onCreate(Bundle b) {
    super.onCreate(b);
    getWindow().setStatusBarColor(0xFF0B6623);
    try { web = new WebView(this); }
    catch (Throwable t) {
      // No usable Android System WebView on this phone (missing, disabled or out of date):
      // the application still opens, with native screens.
      android.util.Log.e("RohingyaKeyboard", "WebView unavailable", t);
      web = null; setContentView(nativeScreen()); return;
    }
    WebSettings s = web.getSettings();
    s.setJavaScriptEnabled(true);
    s.setAllowFileAccess(false);          // file:// pages are refused; the packaged assets still load
    s.setAllowContentAccess(false);
    s.setGeolocationEnabled(false);
    s.setDomStorageEnabled(false);
    s.setDatabaseEnabled(false);
    s.setSaveFormData(false);
    s.setMixedContentMode(WebSettings.MIXED_CONTENT_NEVER_ALLOW);
    s.setAllowFileAccessFromFileURLs(false);
    s.setAllowUniversalAccessFromFileURLs(false);
    s.setBlockNetworkLoads(true);
    s.setSupportZoom(false);
    s.setTextZoom(100);
    web.setOverScrollMode(WebView.OVER_SCROLL_NEVER);
    web.setBackgroundColor(0xFFFFFFFF);
    // Only the local screens file may be shown. Every other address is refused.
    web.setWebViewClient(new WebViewClient() {
      @Override public void onPageFinished(WebView v, String url) {
        // Tablets (smallest width 600 dp or more): larger text and pictures.
        if (getResources().getConfiguration().smallestScreenWidthDp >= 600)
          v.evaluateJavascript("document.documentElement.classList.add('tab')", null);
      }
      @Override public boolean shouldOverrideUrlLoading(WebView v, String url) {
        // Only the designer's website may be opened, and only in the external browser.
        if ("https://www.shofialom.com/".equals(url)) {
          try { startActivity(new Intent(Intent.ACTION_VIEW, android.net.Uri.parse(url))); } catch (Exception e) { }
        }
        return true;
      }
    });
    web.addJavascriptInterface(new Bridge(), "AndroidApp");
    if ((getApplicationInfo().flags & android.content.pm.ApplicationInfo.FLAG_DEBUGGABLE) != 0) WebView.setWebContentsDebuggingEnabled(true);
    // Screen size from the system configuration (dp), used by the page to scale up on tablets.
    web.loadUrl("file:///android_asset/app.html?sw=" + getResources().getConfiguration().smallestScreenWidthDp);
    // Android 13 and later: the system Back button and back gesture return to the previous screen
    // inside the application; only the start screen closes it.
    if (Build.VERSION.SDK_INT >= 33) {
      getOnBackInvokedDispatcher().registerOnBackInvokedCallback(
        android.window.OnBackInvokedDispatcher.PRIORITY_DEFAULT, this::goBack);
    }
    // Edge-to-edge (Android 15+): keep the page clear of the status bar and the navigation bar.
    LinearLayout root = new LinearLayout(this);
    root.setOrientation(LinearLayout.VERTICAL);
    root.setBackgroundColor(0xFFFFFFFF);
    final View top = new View(this); top.setBackgroundColor(0xFF0F7A2E);
    final View bot = new View(this); bot.setBackgroundColor(0xFFFFFFFF);
    root.addView(top, new LinearLayout.LayoutParams(-1, 0));
    root.addView(web, new LinearLayout.LayoutParams(-1, 0, 1f));
    root.addView(bot, new LinearLayout.LayoutParams(-1, 0));
    root.setOnApplyWindowInsetsListener((v, in) -> {
      int t, bt;
      if (Build.VERSION.SDK_INT >= 30) {
        android.graphics.Insets i = in.getInsets(WindowInsets.Type.systemBars() | WindowInsets.Type.displayCutout());
        t = i.top; bt = i.bottom;
      } else { t = in.getSystemWindowInsetTop(); bt = in.getSystemWindowInsetBottom(); }
      top.getLayoutParams().height = t; bot.getLayoutParams().height = bt;
      top.requestLayout(); bot.requestLayout();
      return in;
    });
    if (Build.VERSION.SDK_INT >= 30 && getWindow().getInsetsController() != null) {
      getWindow().setDecorFitsSystemWindows(false);
      getWindow().getInsetsController().setSystemBarsAppearance(android.view.WindowInsetsController.APPEARANCE_LIGHT_NAVIGATION_BARS,
          android.view.WindowInsetsController.APPEARANCE_LIGHT_NAVIGATION_BARS | android.view.WindowInsetsController.APPEARANCE_LIGHT_STATUS_BARS);
    }
    setContentView(root);
  }

  private int state() {
    try {
      InputMethodManager imm = (InputMethodManager) getSystemService(Context.INPUT_METHOD_SERVICE);
      boolean on = false;
      for (InputMethodInfo i : imm.getEnabledInputMethodList()) if (i.getPackageName().equals(getPackageName())) on = true;
      if (!on) return 0;
      String cur = Settings.Secure.getString(getContentResolver(), Settings.Secure.DEFAULT_INPUT_METHOD);
      return cur != null && cur.startsWith(getPackageName() + "/") ? 2 : 1;
    } catch (Throwable t) { return 0; }
  }

  private void refresh() { if (web != null) web.evaluateJavascript("window.refresh&&refresh()", null); else refreshNative(); }

  // Live state: advance as soon as the keyboard is enabled or selected (no need to leave and return).
  private final android.database.ContentObserver imeObserver = new android.database.ContentObserver(new android.os.Handler(android.os.Looper.getMainLooper())) {
    @Override public void onChange(boolean self) { refresh(); }
  };
  @Override protected void onResume() {
    super.onResume(); Stats.touch(this); refresh();
    getContentResolver().registerContentObserver(Settings.Secure.getUriFor(Settings.Secure.DEFAULT_INPUT_METHOD), false, imeObserver);
    getContentResolver().registerContentObserver(Settings.Secure.getUriFor(Settings.Secure.ENABLED_INPUT_METHODS), false, imeObserver);
  }
  @Override protected void onPause() { super.onPause(); getContentResolver().unregisterContentObserver(imeObserver); }
  @Override public void onWindowFocusChanged(boolean f) { super.onWindowFocusChanged(f); if (f) { refresh(); if (web != null) web.postDelayed(this::refresh, 400); else refreshNative(); } }


  @Override public void onBackPressed() { goBack(); }
  private void goBack() {
    if (web == null) { finish(); return; }
    web.evaluateJavascript("window.back?back():false", v -> { if (!"true".equals(v)) finish(); });
  }

  /** Opens the system keyboard settings. Some phones have no such screen or refuse it: then the general
   *  settings open, and as a last resort the keyboard picker. The application never closes because of it. */
  void openKeyboardSettings() {
    Intent[] tries = { new Intent(Settings.ACTION_INPUT_METHOD_SETTINGS), new Intent(Settings.ACTION_SETTINGS) };
    for (Intent in : tries) {
      try { in.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK); startActivity(in); return; } catch (Throwable ignored) { }
    }
    try { ((InputMethodManager) getSystemService(Context.INPUT_METHOD_SERVICE)).showInputMethodPicker(); } catch (Throwable ignored) { }
  }
  void openKeyboardPicker() {
    try { ((InputMethodManager) getSystemService(Context.INPUT_METHOD_SERVICE)).showInputMethodPicker(); } catch (Throwable ignored) { }
  }

  // ---- native screens, used only when the WebView cannot be created ----
  private android.widget.TextView nStep, nTitle, nBody; private android.widget.Button nBtn; private android.widget.EditText nField;
  private View nativeScreen() {
    float d = getResources().getDisplayMetrics().density;
    android.widget.ScrollView sc = new android.widget.ScrollView(this); sc.setBackgroundColor(0xFFFFFFFF);
    LinearLayout col = new LinearLayout(this); col.setOrientation(LinearLayout.VERTICAL); sc.addView(col);
    LinearLayout head = new LinearLayout(this); head.setOrientation(LinearLayout.VERTICAL);
    head.setBackground(new android.graphics.drawable.GradientDrawable(android.graphics.drawable.GradientDrawable.Orientation.TL_BR, new int[]{0xFF0F7A2E, 0xFF0B6623, 0xFF085019}));
    head.setPadding((int) (24 * d), (int) (28 * d), (int) (24 * d), (int) (28 * d));
    android.widget.TextView t1 = new android.widget.TextView(this); t1.setText(getString(R.string.app_name)); t1.setTextColor(0xFFFFFFFF); t1.setTextSize(22); t1.setTypeface(null, android.graphics.Typeface.BOLD);
    android.widget.TextView t2 = new android.widget.TextView(this); t2.setText("Rohingya Language Institute"); t2.setTextColor(0xFFE6F2EA); t2.setTextSize(14);
    head.addView(t1); head.addView(t2);
    View gold = new View(this); gold.setBackgroundColor(0xFFD4AF37);
    col.addView(head); col.addView(gold, new LinearLayout.LayoutParams(-1, (int) (4 * d)));
    LinearLayout body = new LinearLayout(this); body.setOrientation(LinearLayout.VERTICAL); body.setPadding((int) (24 * d), (int) (28 * d), (int) (24 * d), (int) (28 * d));
    nStep = new android.widget.TextView(this); nStep.setTextColor(0xFF0B6623); nStep.setTextSize(14); nStep.setTypeface(null, android.graphics.Typeface.BOLD);
    nTitle = new android.widget.TextView(this); nTitle.setTextColor(0xFF12301C); nTitle.setTextSize(22); nTitle.setTypeface(null, android.graphics.Typeface.BOLD); nTitle.setPadding(0, (int) (6 * d), 0, (int) (8 * d));
    nBody = new android.widget.TextView(this); nBody.setTextColor(0xFF333333); nBody.setTextSize(16);
    nBtn = new android.widget.Button(this); nBtn.setTextColor(0xFF12301C); nBtn.setTextSize(16); nBtn.setAllCaps(false);
    android.graphics.drawable.GradientDrawable g = new android.graphics.drawable.GradientDrawable(android.graphics.drawable.GradientDrawable.Orientation.TOP_BOTTOM, new int[]{0xFFF5D46A, 0xFFD4AF37});
    g.setCornerRadius(99 * d); g.setStroke((int) d, 0xFFA8861F); nBtn.setBackground(g);
    LinearLayout.LayoutParams bp = new LinearLayout.LayoutParams(-1, (int) (52 * d)); bp.topMargin = (int) (22 * d); nBtn.setLayoutParams(bp);
    nField = new android.widget.EditText(this); nField.setHint("Enter text here"); nField.setTextSize(22); nField.setMinLines(2); nField.setGravity(android.view.Gravity.TOP); nField.setVisibility(View.GONE);
    LinearLayout.LayoutParams fp = new LinearLayout.LayoutParams(-1, -2); fp.topMargin = (int) (22 * d); nField.setLayoutParams(fp);
    android.widget.TextView credit = new android.widget.TextView(this); credit.setText("Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute"); credit.setTextColor(0xFF666666); credit.setTextSize(14); credit.setPadding(0, (int) (40 * d), 0, 0);
    body.addView(nStep); body.addView(nTitle); body.addView(nBody); body.addView(nBtn); body.addView(nField); body.addView(credit);
    col.addView(body);
    refreshNative();
    return sc;
  }
  private void refreshNative() {
    if (nStep == null) return;
    int st = state();
    if (st == 0) { nStep.setText("Step 1 of 2"); nTitle.setText("Enable the keyboard"); nBody.setText("Switch on the keyboard in the system settings."); nBtn.setText("Open the settings"); nBtn.setOnClickListener(v -> openKeyboardSettings()); nBtn.setVisibility(View.VISIBLE); nField.setVisibility(View.GONE); }
    else if (st == 1) { nStep.setText("Step 2 of 2"); nTitle.setText("Select the input method"); nBody.setText("Select RLI Rohingya Phonetic as the input method."); nBtn.setText("Select the keyboard"); nBtn.setOnClickListener(v -> openKeyboardPicker()); nBtn.setVisibility(View.VISIBLE); nField.setVisibility(View.GONE); }
    else { nStep.setText("Ready"); nTitle.setText("Test the keyboard"); nBody.setText(fontOk() ? "The keyboard is ready. Enter text here." : "The keyboard is ready. Enter text here. " + NO_FONT); nBtn.setVisibility(View.GONE); nField.setVisibility(View.VISIBLE); }
  }

  boolean fontOk() {
    try { return new android.graphics.Paint().hasGlyph(new String(Character.toChars(0x10D0C)) + new String(Character.toChars(0x10D1F)) + new String(Character.toChars(0x10D07))); } catch (Throwable t) { return true; }
  }
  static final String NO_FONT = "This phone has no system font for the Rohingya Script. The keyboard displays its keys correctly, but other applications may show empty boxes instead of the letters until the phone receives a system update.";

  class Bridge {
    @JavascriptInterface public int state() { return SetupActivity.this.state(); }
    @JavascriptInterface public void enable() { runOnUiThread(SetupActivity.this::openKeyboardSettings); }
    @JavascriptInterface public void pick() { runOnUiThread(SetupActivity.this::openKeyboardPicker); }
    /** True when the phone's own fonts can draw the Rohingya Script (other applications then show the typed letters). */
    @JavascriptInterface public boolean fontOk() { return SetupActivity.this.fontOk(); }
    @JavascriptInterface public String version() {
      try { android.content.pm.PackageInfo i = getPackageManager().getPackageInfo(getPackageName(), 0); return i.versionName + " (build " + i.versionCode + ")"; } catch (Exception e) { return "1.0"; }
    }
  }
}
