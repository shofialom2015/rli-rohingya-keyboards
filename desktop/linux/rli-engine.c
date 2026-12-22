// RLI Rohingya Phonetic for Linux: native IBus input method (C shell over the Rust engine).
// Rohingya Keyboard by RLI. Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute.
// The typing rules (layout, automatic Sakin) come from the same Rust engine as every other system
// (librsk_desktop, linked in statically). Nothing typed is stored or sent; this program has no network code.
#include <ibus.h>
#include <string.h>
#include "../windows/rsk.h"

#define KEEP 64  /* characters of text before the cursor that the rules need */

typedef struct {
  IBusEngine parent;
  GString *buf;      /* what we typed, used when the app does not share the text before the cursor */
  gboolean altgr;    /* Right Alt held */
  int field;         /* 0 normal text, 1 password/number/email/URL field (no automatic Sakin) */
  gchar **sug;       /* word suggestions now shown (same list and rules as the phone), or NULL */
  int nsug, sel;     /* how many; which one is highlighted (-1: none, the keys type as usual) */
  IBusLookupTable *table;
} RliEngine;
typedef struct { IBusEngineClass parent; } RliEngineClass;

GType rli_engine_get_type(void);
G_DEFINE_TYPE(RliEngine, rli_engine, IBUS_TYPE_ENGINE)

/* Keep only the last KEEP characters of s. */
static void keep_tail(GString *s) {
  glong n = g_utf8_strlen(s->str, -1);
  if (n > KEEP) {
    const char *p = g_utf8_offset_to_pointer(s->str, n - KEEP);
    g_string_erase(s, 0, p - s->str);
  }
}
/* Remove the last n characters of s. */
static void drop_tail(GString *s, glong n) {
  glong len = g_utf8_strlen(s->str, -1);
  if (n >= len) { g_string_truncate(s, 0); return; }
  const char *p = g_utf8_offset_to_pointer(s->str, len - n);
  g_string_truncate(s, p - s->str);
}

/* Text before the cursor (last KEEP characters), newly allocated. */
static char *before_cursor(RliEngine *e) {
  IBusEngine *ie = (IBusEngine *)e;
  if (ie->client_capabilities & IBUS_CAP_SURROUNDING_TEXT) {
    IBusText *t = NULL; guint cursor = 0, anchor = 0;
    ibus_engine_get_surrounding_text(ie, &t, &cursor, &anchor);
    if (t && t->text) {
      const char *s = t->text;
      glong len = g_utf8_strlen(s, -1);
      if ((glong)cursor > len) cursor = (guint)len;
      glong from = (glong)cursor > KEEP ? (glong)cursor - KEEP : 0;
      const char *a = g_utf8_offset_to_pointer(s, from), *b = g_utf8_offset_to_pointer(s, cursor);
      return g_strndup(a, b - a);
    }
  }
  return g_strdup(e->buf->str);
}

static void apply(RliEngine *e, RskResult r) {
  IBusEngine *ie = (IBusEngine *)e;
  if (r.action == 2) {
    if (r.delete_chars) {
      ibus_engine_delete_surrounding_text(ie, -(gint)r.delete_chars, r.delete_chars);
      drop_tail(e->buf, r.delete_chars);
    }
    if (r.insert && *r.insert) {
      ibus_engine_commit_text(ie, ibus_text_new_from_string(r.insert));
      g_string_append(e->buf, r.insert);
      keep_tail(e->buf);
    }
  }
  rsk_free(r.insert);
}

/* ---- Word suggestions: the same list and rules as the phone keyboard ----
   They appear in a row under the cursor while a word is typed. Click one, or press Up arrow to step into
   the row, Left/Right to move, Enter or Space to choose, Esc to close. Without Up arrow every key types as usual. */
static void hide_sug(RliEngine *e) {
  if (e->sug) { g_strfreev(e->sug); e->sug = NULL; }
  e->nsug = 0; e->sel = -1;
  ibus_engine_hide_lookup_table((IBusEngine *)e);
}
static void draw_sug(RliEngine *e) {
  ibus_lookup_table_clear(e->table);
  for (int i = 0; i < e->nsug; i++) {
    ibus_lookup_table_append_candidate(e->table, ibus_text_new_from_string(e->sug[i]));
    ibus_lookup_table_set_label(e->table, i, ibus_text_new_from_string(""));
  }
  ibus_lookup_table_set_cursor_visible(e->table, e->sel >= 0);
  if (e->sel >= 0) ibus_lookup_table_set_cursor_pos(e->table, (guint)e->sel);
  ibus_engine_update_lookup_table((IBusEngine *)e, e->table, TRUE);
}
/* Suggestions for the text that is now before the cursor. */
static void show_sug(RliEngine *e, const char *before) {
  hide_sug(e);
  char *list = rsk_suggest(before, 3, e->field);
  if (!list) return;
  e->sug = g_strsplit(list, "\x01", 8);
  rsk_free(list);
  e->nsug = (int)g_strv_length(e->sug);
  if (e->nsug == 0) { hide_sug(e); return; }
  draw_sug(e);
}
/* The text before the cursor after an edit: b with the last n characters removed and ins added. */
static char *after_edit(const char *b, guint n, const char *ins) {
  GString *t = g_string_new(b);
  drop_tail(t, n);
  if (ins) g_string_append(t, ins);
  return g_string_free(t, FALSE);
}
static void pick_sug(RliEngine *e, int i) {
  if (i < 0 || i >= e->nsug) return;
  char *b = before_cursor(e);
  apply(e, rsk_pick(b, e->sug[i]));
  g_free(b);
  hide_sug(e);
}
static void rli_candidate_clicked(IBusEngine *ie, guint index, guint button, guint state) {
  (void)button; (void)state;
  pick_sug((RliEngine *)ie, (int)index);
}

static gboolean rli_process_key_event(IBusEngine *ie, guint keyval, guint keycode, guint state) {
  RliEngine *e = (RliEngine *)ie;
  gboolean release = (state & IBUS_RELEASE_MASK) != 0;
  if (keyval == IBUS_KEY_Alt_R || keyval == IBUS_KEY_ISO_Level3_Shift) { e->altgr = !release; return FALSE; }
  if (release) return FALSE;
  gboolean altgr = e->altgr || (state & IBUS_MOD5_MASK);
  if (e->nsug > 0 && !(state & (IBUS_CONTROL_MASK | IBUS_MOD1_MASK | IBUS_SUPER_MASK | IBUS_SHIFT_MASK))) {
    if (e->sel < 0 && keyval == IBUS_KEY_Up) { e->sel = 0; draw_sug(e); return TRUE; }
    if (e->sel >= 0) {
      switch (keyval) {
        case IBUS_KEY_Left: case IBUS_KEY_Up: if (e->sel > 0) e->sel--; draw_sug(e); return TRUE;
        case IBUS_KEY_Right: case IBUS_KEY_Down: if (e->sel < e->nsug - 1) e->sel++; draw_sug(e); return TRUE;
        case IBUS_KEY_Return: case IBUS_KEY_KP_Enter: case IBUS_KEY_space: pick_sug(e, e->sel); return TRUE;
        case IBUS_KEY_Escape: hide_sug(e); return TRUE;
      }
      e->sel = -1;                                  /* any other key: leave the row and type as usual */
    }
  }
  if ((state & (IBUS_CONTROL_MASK | IBUS_SUPER_MASK | IBUS_META_MASK)) || ((state & IBUS_MOD1_MASK) && !altgr)) {
    g_string_truncate(e->buf, 0); hide_sug(e);
    return FALSE;                                   /* shortcuts go to the application */
  }
  if (keyval == IBUS_KEY_Return || keyval == IBUS_KEY_KP_Enter || keyval == IBUS_KEY_ISO_Enter || keyval == IBUS_KEY_Tab) {
    char *b = before_cursor(e);
    apply(e, rsk_end_of_line(b, e->field));         /* automatic Sakin before the new line */
    g_free(b);
    g_string_truncate(e->buf, 0); hide_sug(e);
    return FALSE;                                   /* the app still gets Enter / Tab */
  }
  if (keyval == IBUS_KEY_BackSpace) {
    char *b = before_cursor(e), *a = after_edit(b, 1, NULL);
    drop_tail(e->buf, 1); show_sug(e, a);            /* the app deletes; suggestions follow the shorter word */
    g_free(a); g_free(b);
    return FALSE;
  }
  switch (keyval) {
    case IBUS_KEY_Left: case IBUS_KEY_Right: case IBUS_KEY_Up: case IBUS_KEY_Down: case IBUS_KEY_Home:
    case IBUS_KEY_End: case IBUS_KEY_Page_Up: case IBUS_KEY_Page_Down: case IBUS_KEY_Escape:
      g_string_truncate(e->buf, 0); hide_sug(e); return FALSE;
  }
  if (keycode >= 71 && keycode <= 82 && !(keyval >= IBUS_KEY_KP_0 && keyval <= IBUS_KEY_KP_9))
    return FALSE;                                   /* number pad with Num Lock off: Home, End, arrows ... */
  uint32_t mods = ((state & IBUS_SHIFT_MASK) ? 1u : 0u) | (altgr ? 2u : 0u);
  char *b = before_cursor(e);
  RskResult r = rsk_press(b, 2, keycode, mods, e->field);
  if (r.action == 0) { rsk_free(r.insert); g_free(b); hide_sug(e); return FALSE; }
  char *a = r.action == 2 ? after_edit(b, r.delete_chars, r.insert) : NULL;
  g_free(b);
  apply(e, r);
  if (a) { show_sug(e, a); g_free(a); }
  return TRUE;
}

static void rli_set_content_type(IBusEngine *ie, guint purpose, guint hints) {
  (void)hints;
  RliEngine *e = (RliEngine *)ie;
  e->field = (purpose == IBUS_INPUT_PURPOSE_PASSWORD || purpose == IBUS_INPUT_PURPOSE_PIN ||
              purpose == IBUS_INPUT_PURPOSE_URL || purpose == IBUS_INPUT_PURPOSE_EMAIL ||
              purpose == IBUS_INPUT_PURPOSE_NUMBER || purpose == IBUS_INPUT_PURPOSE_DIGITS ||
              purpose == IBUS_INPUT_PURPOSE_PHONE) ? 1 : 0;
}
static void rli_reset(IBusEngine *ie) { g_string_truncate(((RliEngine *)ie)->buf, 0); hide_sug((RliEngine *)ie); }
static void rli_focus_out(IBusEngine *ie) { RliEngine *e = (RliEngine *)ie; g_string_truncate(e->buf, 0); e->altgr = FALSE; hide_sug(e); }

static void rli_engine_init(RliEngine *e) {
  e->buf = g_string_new(NULL); e->altgr = FALSE; e->field = 0;
  e->sug = NULL; e->nsug = 0; e->sel = -1;
  e->table = g_object_ref_sink(ibus_lookup_table_new(3, 0, FALSE, FALSE));
  ibus_lookup_table_set_orientation(e->table, IBUS_ORIENTATION_HORIZONTAL);
}
static void rli_engine_finalize(GObject *o) {
  RliEngine *e = (RliEngine *)o;
  g_string_free(e->buf, TRUE);
  if (e->sug) g_strfreev(e->sug);
  g_object_unref(e->table);
  G_OBJECT_CLASS(rli_engine_parent_class)->finalize(o);
}
static void rli_engine_class_init(RliEngineClass *k) {
  IBusEngineClass *ek = IBUS_ENGINE_CLASS(k);
  ek->process_key_event = rli_process_key_event;
  ek->set_content_type = rli_set_content_type;
  ek->reset = rli_reset;
  ek->focus_in = rli_reset;
  ek->focus_out = rli_focus_out;
  ek->candidate_clicked = rli_candidate_clicked;
  G_OBJECT_CLASS(k)->finalize = rli_engine_finalize;
}

int main(int argc, char **argv) {
  gboolean by_ibus = argc > 1 && strcmp(argv[1], "--ibus") == 0;
  ibus_init();
  IBusBus *bus = ibus_bus_new();
  if (!ibus_bus_is_connected(bus)) { g_printerr("IBus is not running\n"); return 1; }
  g_signal_connect(bus, "disconnected", G_CALLBACK(ibus_quit), NULL);
  IBusFactory *factory = ibus_factory_new(ibus_bus_get_connection(bus));
  ibus_factory_add_engine(factory, "rli-rohingya", rli_engine_get_type());
  if (by_ibus) {
    ibus_bus_request_name(bus, "org.rli.RohingyaKeyboard", 0);
  } else {
    IBusComponent *c = ibus_component_new("org.rli.RohingyaKeyboard", "RLI Rohingya Phonetic", "2.0.9",
                                          "MIT", "Shofi Alom",
                                          "https://www.rohingyalanguageinstitute.org", "", "rli-keyboard");
    ibus_component_add_engine(c, ibus_engine_desc_new("rli-rohingya", "RLI Rohingya Phonetic",
                              "Rohingya Keyboard by RLI", "rhg", "MIT", "Shofi Alom", "", "us"));
    ibus_bus_register_component(bus, c);
  }
  ibus_main();
  return 0;
}
