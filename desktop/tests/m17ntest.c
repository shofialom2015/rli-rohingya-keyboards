// Feeds key names to the m17n input method and prints the resulting text (with surrounding text support).
#include <m17n.h>
#include <stdio.h>
#include <string.h>
static MText *buf;
static void get_surr(MInputContext *ic, MSymbol cmd) {
  int n = (int)(long)mplist_value((MPlist*)ic->plist);
  int L = mtext_len(buf);
  MText *t;
  if (n < 0) { int from = L + n < 0 ? 0 : L + n; t = mtext_copy(mtext(), 0, buf, from, L); }
  else t = mtext();
  mplist_set(ic->plist, Mtext, t); m17n_object_unref(t);
}
static void del_surr(MInputContext *ic, MSymbol cmd) {
  int n = (int)(long)mplist_value((MPlist*)ic->plist);
  int L = mtext_len(buf);
  if (n < 0) mtext_del(buf, L + n, L);
}
int main(int argc, char **argv) {
  M17N_INIT();
  buf = mtext();
  MInputMethod *im = minput_open_im(msymbol("rhg"), msymbol("rli-phonetic"), NULL);
  if (!im) { fprintf(stderr, "open failed\n"); return 1; }
  mplist_put_func(im->driver.callback_list, Minput_get_surrounding_text, M17N_FUNC(get_surr));
  mplist_put_func(im->driver.callback_list, Minput_delete_surrounding_text, M17N_FUNC(del_surr));
  MInputContext *ic = minput_create_ic(im, NULL);
  char line[256];
  while (fgets(line, sizeof line, stdin)) {
    line[strcspn(line, "\n")] = 0;
    if (!strcmp(line, "RESET")) { mtext_del(buf, 0, mtext_len(buf)); continue; }
    if (!strcmp(line, "PRINT")) {
      char out[1024]; int n = mconv_encode_buffer(Mcoding_utf_8, buf, (unsigned char*)out, sizeof out - 1);
      out[n] = 0; printf("%s\n", out); continue;
    }
    MSymbol key = msymbol(line);
    MText *prod = mtext();
    if (minput_filter(ic, key, NULL) == 0) {
      minput_lookup(ic, key, NULL, prod);
      mtext_cat(buf, prod);   // unhandled: the key's own char would be typed by the app
      if (mtext_len(prod) == 0 && strlen(line) == 1) mtext_cat_char(buf, line[0]);
    } else {
      minput_lookup(ic, Mnil, NULL, prod);
      mtext_cat(buf, prod);
    }
    m17n_object_unref(prod);
  }
  return 0;
}
