// Places where this keyboard must stay out: the program has switched keyboards off for the text, or the text is a
// password or a PIN. The key then goes to the program unchanged, and nothing of the text is read or shown.
//
// Two signs are looked at, both set by the program that owns the text:
//   GUID_COMPARTMENT_KEYBOARD_DISABLED   the program asks every keyboard to pass its keys through
//   GUID_PROP_INPUTSCOPE                 the kind of text: password, numeric password, PIN
// GUID_COMPARTMENT_EMPTYCONTEXT is not a reason by itself: it only says that the text service has no text to work on.
#pragma once
#include <windows.h>
#include <msctf.h>
#include <inputscope.h>
#include <new>

namespace passwordbox {

// Values from the Windows SDK inputscope.h; the MinGW libraries do not carry them.
static const GUID KIND_OF_TEXT = {0x1713dd5a, 0x68e7, 0x4a5b, {0x9a, 0xf6, 0x59, 0x2a, 0x59, 0x5c, 0x77, 0x8d}};   // GUID_PROP_INPUTSCOPE
static const IID IID_InputScope = {0xfde1eaee, 0x6924, 0x4cdf, {0x91, 0xe7, 0xda, 0x38, 0xcf, 0xf5, 0x55, 0x9d}};     // IID_ITfInputScope

enum Reason { NONE = 0, KEYBOARD_OFF = 1, PASSWORD = 2 };

inline bool is_secret_scope(InputScope s) {
  return s == IS_PASSWORD || s == IS_NUMERIC_PASSWORD || s == IS_NUMERIC_PIN || s == IS_ALPHANUMERIC_PIN || s == IS_ALPHANUMERIC_PIN_SET;
}

inline bool keyboard_off(ITfContext *ctx) {
  ITfCompartmentMgr *all = nullptr;
  if (FAILED(ctx->QueryInterface(IID_ITfCompartmentMgr, (void **)&all)) || !all) return false;
  bool off = false;
  ITfCompartment *one = nullptr;
  if (SUCCEEDED(all->GetCompartment(GUID_COMPARTMENT_KEYBOARD_DISABLED, &one)) && one) {
    VARIANT v; VariantInit(&v);
    if (one->GetValue(&v) == S_OK && v.vt == VT_I4) off = v.lVal != 0;
    VariantClear(&v);
    one->Release();
  }
  all->Release();
  return off;
}

// The kind of text at the cursor, asked with the cookie of a session that is already open. The text itself is not read.
// `known` says whether there was an answer: a program that gives no cursor has not answered.
inline bool scope_is_secret(ITfContext *ctx, TfEditCookie ec, bool *known = nullptr) {
  TF_SELECTION sel = {}; ULONG got = 0;
  if (FAILED(ctx->GetSelection(ec, TF_DEFAULT_SELECTION, 1, &sel, &got)) || got != 1 || !sel.range) return false;
  if (known) *known = true;
  bool secret = false;
  ITfReadOnlyProperty *kind = nullptr;
  if (SUCCEEDED(ctx->GetAppProperty(KIND_OF_TEXT, &kind)) && kind) {
    VARIANT v; VariantInit(&v);
    if (kind->GetValue(ec, sel.range, &v) == S_OK && v.vt == VT_UNKNOWN && v.punkVal) {
      ITfInputScope *scope = nullptr;
      if (SUCCEEDED(v.punkVal->QueryInterface(IID_InputScope, (void **)&scope)) && scope) {
        InputScope *list = nullptr; UINT n = 0;
        if (SUCCEEDED(scope->GetInputScopes(&list, &n)) && list) {
          for (UINT i = 0; i < n && !secret; i++) secret = is_secret_scope(list[i]);
          CoTaskMemFree(list);
        }
        scope->Release();
      }
    }
    VariantClear(&v);
    kind->Release();
  }
  sel.range->Release();
  return secret;
}

class ScopeSession final : public ITfEditSession {
  LONG refs = 1;
  ITfContext *ctx;
  LONG *loaded;                       // the DLL stays in memory while a program holds this session
public:
  bool secret = false, known = false;
  ScopeSession(ITfContext *c, LONG *count) : ctx(c), loaded(count) { ctx->AddRef(); InterlockedIncrement(loaded); }
  ~ScopeSession() { ctx->Release(); InterlockedDecrement(loaded); }
  STDMETHODIMP QueryInterface(REFIID riid, void **pp) override {
    if (!pp) return E_POINTER;
    if (IsEqualIID(riid, IID_IUnknown) || IsEqualIID(riid, IID_ITfEditSession)) { *pp = this; AddRef(); return S_OK; }
    *pp = nullptr; return E_NOINTERFACE;
  }
  STDMETHODIMP_(ULONG) AddRef() override { return InterlockedIncrement(&refs); }
  STDMETHODIMP_(ULONG) Release() override { const LONG n = InterlockedDecrement(&refs); if (!n) delete this; return n; }
  STDMETHODIMP DoEditSession(TfEditCookie ec) override { secret = scope_is_secret(ctx, ec, &known); return S_OK; }
};

// The answer for the text in use. The switch-off setting is read at every key, which needs no session. The kind of text
// is asked once and kept for a second at most, because a program may change it under a standing focus (a button that
// shows the password, another box of the same window). It is asked again at once after the focus moved to another text
// (`moves` counts those reports) and after a key that may move it (forget). The question is only ever put for now,
// never for later, so it cannot run between two letters. A program that refuses it is asked again at the next key;
// until it answers, the last answer for the same text stands, and a text never answered for is ordinary text, so
// typing works as before.
class Answer {
  ITfContext *of = nullptr;           // compared only, never called: forgotten when the focus moves
  LONG moves_then = 0;
  DWORD asked_at = 0;
  bool known = false, secret = false;
  Reason told = NONE;
public:
  static const DWORD KEPT = 1000;
  Reason reason(ITfContext *ctx, TfClientId cid, LONG *loaded, const LONG &moves, DWORD now) {
    if (!ctx) return NONE;
    if (ctx != of || moves != moves_then) { of = ctx; moves_then = moves; known = secret = false; }
    else if (now - asked_at > KEPT) known = false;
    if (keyboard_off(ctx)) return KEYBOARD_OFF;
    if (known) return secret ? PASSWORD : NONE;
    const LONG asked_for = moves_then;
    bool answer = secret;
    if (ScopeSession *s = new (std::nothrow) ScopeSession(ctx, loaded)) {
      HRESULT hr = E_FAIL;
      if (SUCCEEDED(ctx->RequestEditSession(cid, s, TF_ES_SYNC | TF_ES_READ, &hr)) && SUCCEEDED(hr) && s->known) {
        answer = s->secret;
        // The program may have moved the focus, or asked about another key, while it answered: then it is not kept.
        if (of == ctx && moves_then == asked_for && moves == asked_for) { secret = answer; known = true; asked_at = now; }
      }
      s->Release();
    }
    return answer ? PASSWORD : NONE;
  }
  void forget() { known = false; }
  // True when this differs from what was last noted. The recorder gets one line per change and none per key, which
  // would give away how long a password is.
  bool news(Reason r) { const bool differs = r != told; told = r; return differs; }
};

}  // namespace passwordbox
