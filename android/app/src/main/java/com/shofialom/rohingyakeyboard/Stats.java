package com.shofialom.rohingyakeyboard;

import android.content.Context;
import android.content.SharedPreferences;
import android.os.Build;
import java.io.OutputStream;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import java.text.SimpleDateFormat;
import java.util.Date;
import java.util.Locale;
import java.util.TimeZone;
import javax.net.ssl.HttpsURLConnection;
import org.json.JSONObject;

/**
 * Anonymous usage statistics.
 * Sends: application version, platform, Android version, device model, language and country settings.
 * Never sends: typed text, any identifier, any account. Nothing is read from the keyboard.
 * At most one "day" message per day of use and one "active" message per 15 minutes of use.
 */
final class Stats {
  private static final String URL_PING = "https://www.shofialom.com/wp-json/rli-kbd/v1/ping";
  private static final long SLOT_MS = 15 * 60 * 1000L;
  private Stats() {}

  static void touch(Context c) {
    try {
      final SharedPreferences p = c.getApplicationContext().getSharedPreferences("stats", Context.MODE_PRIVATE);
      long now = System.currentTimeMillis();
      SimpleDateFormat f = new SimpleDateFormat("yyyy-MM-dd", Locale.US);
      f.setTimeZone(TimeZone.getTimeZone("UTC"));
      String day = f.format(new Date(now));
      boolean newDay = !day.equals(p.getString("day", ""));
      boolean active = now - p.getLong("active", 0L) >= SLOT_MS;
      if (!newDay && !active) return;
      SharedPreferences.Editor e = p.edit();
      if (newDay) e.putString("day", day);
      e.putLong("active", now).apply();
      final String version = c.getPackageManager().getPackageInfo(c.getPackageName(), 0).versionName;
      final boolean d = newDay;
      new Thread(() -> { if (d) send("d", version); send("a", version); }).start();
    } catch (Exception ignored) { }
  }

  private static void send(String kind, String version) {
    HttpsURLConnection h = null;
    try {
      Locale l = Locale.getDefault();
      JSONObject o = new JSONObject();
      o.put("k", kind); o.put("p", "android"); o.put("v", version);
      o.put("os", Build.VERSION.RELEASE); o.put("m", Build.MANUFACTURER + " " + Build.MODEL);
      o.put("l", l.getLanguage()); o.put("c", l.getCountry());
      byte[] body = o.toString().getBytes(StandardCharsets.UTF_8);
      h = (HttpsURLConnection) new URL(URL_PING).openConnection();
      h.setConnectTimeout(5000); h.setReadTimeout(5000);
      h.setRequestMethod("POST"); h.setDoOutput(true); h.setUseCaches(false);
      h.setInstanceFollowRedirects(false);
      h.setRequestProperty("Content-Type", "application/json");
      h.setRequestProperty("User-Agent", "RohingyaKeyboard");
      h.setFixedLengthStreamingMode(body.length);
      try (OutputStream out = h.getOutputStream()) { out.write(body); }
      h.getResponseCode();
    } catch (Exception ignored) {
    } finally { if (h != null) h.disconnect(); }
  }
}
