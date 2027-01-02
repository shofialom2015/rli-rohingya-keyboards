// Checks passwordbox.h against stand-ins for a program's text: which boxes the keyboard stays out of.
// It shows the decision is right; what each real program reports is measured on a real PC.
// Run: g++ -std=c++17 -Wall -fsanitize=address,undefined -Istandin -o /tmp/passwordbox test.cpp && /tmp/passwordbox
#include "../../passwordbox.h"
#include <cstdio>
#include <functional>
#include <vector>
int g_blocks = 0;
template <class I> struct Base : I {
  LONG refs = 1;
  STDMETHODIMP QueryInterface(REFIID, void **pp) override { *pp = nullptr; return E_NOINTERFACE; }
  STDMETHODIMP_(ULONG) AddRef() override { return ++refs; }
  STDMETHODIMP_(ULONG) Release() override { return --refs; }
};
struct Scope : Base<ITfInputScope> {
  std::vector<InputScope> list;
  STDMETHODIMP QueryInterface(REFIID r, void **pp) override {
    if (r == passwordbox::IID_InputScope || r == IID_IUnknown) { *pp = this; AddRef(); return S_OK; }
    *pp = nullptr; return E_NOINTERFACE;
  }
  STDMETHODIMP GetInputScopes(InputScope **p, UINT *n) override {
    *n = (UINT)list.size(); *p = (InputScope *)CoTaskMemAlloc(sizeof(InputScope) * (list.size() + 1));
    for (size_t i = 0; i < list.size(); i++) (*p)[i] = list[i];
    return S_OK;
  }
};
struct Prop : Base<ITfReadOnlyProperty> {
  Scope *scope = nullptr;
  STDMETHODIMP GetValue(TfEditCookie, ITfRange *, VARIANT *v) override {
    if (!scope) return S_FALSE;
    v->vt = VT_UNKNOWN; v->punkVal = scope; scope->AddRef(); return S_OK;
  }
};
struct Comp : Base<ITfCompartment> {
  int state = -1;                                  // -1 = never set
  STDMETHODIMP GetValue(VARIANT *v) override {
    if (state < 0) { v->vt = VT_EMPTY; return S_FALSE; }
    v->vt = VT_I4; v->lVal = state; return S_OK;
  }
};
struct Mgr : Base<ITfCompartmentMgr> {
  Comp disabled, empty;
  STDMETHODIMP GetCompartment(REFGUID g, ITfCompartment **c) override {
    if (g == GUID_COMPARTMENT_KEYBOARD_DISABLED) *c = &disabled;
    else if (g == GUID_COMPARTMENT_EMPTYCONTEXT) *c = &empty;
    else return E_FAIL;
    (*c)->AddRef(); return S_OK;
  }
};
struct Range : Base<ITfRange> {};
struct Ctx : Base<ITfContext> {
  Mgr mgr; Scope scope; Prop prop; Range range;
  bool no_mgr = false, no_prop = false, refuse = false, no_selection = false;
  int sessions = 0;
  std::function<void()> meanwhile;                 // what the program does while it answers
  STDMETHODIMP QueryInterface(REFIID r, void **pp) override {
    if (r == IID_ITfCompartmentMgr && !no_mgr) { *pp = &mgr; mgr.AddRef(); return S_OK; }
    *pp = nullptr; return E_NOINTERFACE;
  }
  STDMETHODIMP RequestEditSession(TfClientId, ITfEditSession *s, DWORD, HRESULT *hr) override {
    sessions++;
    if (meanwhile) { auto f = meanwhile; f(); }
    if (refuse) { *hr = TF_E_SYNCHRONOUS; return S_OK; }
    *hr = s->DoEditSession(1); return S_OK;
  }
  STDMETHODIMP GetSelection(TfEditCookie, ULONG, ULONG, TF_SELECTION *s, ULONG *n) override {
    if (no_selection) { *n = 0; return S_OK; }
    s->range = &range; range.AddRef(); *n = 1; return S_OK;
  }
  STDMETHODIMP GetAppProperty(REFGUID g, ITfReadOnlyProperty **p) override {
    if (no_prop || g != passwordbox::KIND_OF_TEXT) { *p = nullptr; return E_FAIL; }
    *p = &prop; prop.AddRef(); return S_OK;
  }
};
static int bad = 0, all = 0;
static void check(const char *what, Ctx &c, passwordbox::Reason want) {
  LONG loaded = 0;
  const auto got = passwordbox::Answer().reason(&c, 1, &loaded, 0, 0);
  const bool clean = loaded == 0 && c.refs == 1 && c.mgr.refs == 1 && c.mgr.disabled.refs == 1 && c.scope.refs == 1 &&
                     c.prop.refs == 1 && c.range.refs == 1 && g_blocks == 0;
  all++; if (got != want || !clean) bad++;
  std::printf("%s  %s (%d, wanted %d%s)\n", got == want && clean ? "ok  " : "FAIL", what, got, want, clean ? "" : ", something kept");
}
int main() {
  using namespace passwordbox;
  { Ctx c; check("plain text, nothing set", c, NONE); }
  { Ctx c; c.mgr.disabled.state = 0; check("keyboard setting 0", c, NONE); }
  { Ctx c; c.mgr.disabled.state = 1; check("keyboard switched off", c, KEYBOARD_OFF); }
  { Ctx c; c.mgr.disabled.state = 1; c.mgr.empty.state = 1; check("both settings, as Chromium sets them for a password", c, KEYBOARD_OFF); }
  { Ctx c; c.mgr.empty.state = 1; check("only the empty text setting", c, NONE); }
  for (int s : {31, 63, 64, 65, 66}) { Ctx c; c.prop.scope = &c.scope; c.scope.list = {(InputScope)s}; char t[40]; std::sprintf(t, "secret kind %d", s); check(t, c, PASSWORD); }
  for (int s : {0, 1, 5, 29, 32, 50, 61}) { Ctx c; c.prop.scope = &c.scope; c.scope.list = {(InputScope)s}; char t[40]; std::sprintf(t, "ordinary kind %d", s); check(t, c, NONE); }
  { Ctx c; c.prop.scope = &c.scope; c.scope.list = {IS_DEFAULT, IS_PASSWORD}; check("password second in the list", c, PASSWORD); }
  { Ctx c; c.prop.scope = &c.scope; check("empty list", c, NONE); }
  { Ctx c; c.no_mgr = true; c.no_prop = true; check("program offers neither sign", c, NONE); }
  { Ctx c; c.prop.scope = &c.scope; c.scope.list = {IS_PASSWORD}; c.refuse = true; check("program refuses the question", c, NONE); }
  { Ctx c; c.no_selection = true; check("no cursor", c, NONE); }
  LONG n = 0; all++; if (Answer().reason(nullptr, 1, &n, 0, 0) != NONE) { bad++; std::puts("FAIL  no text at all"); } else std::puts("ok    no text at all");
  // One text over time: how often it is asked, and when the answer is looked at again.
  auto step = [&](const char *what, Answer &a, Ctx &c, LONG moves, DWORD now, Reason want, int asked) {
    const Reason got = a.reason(&c, 1, &n, moves, now); const bool ok = got == want && c.sessions == asked && n == 0 && c.refs == 1;
    all++; if (!ok) bad++;
    std::printf("%s  %s (%d asked %d, wanted %d asked %d)\n", ok ? "ok  " : "FAIL", what, got, c.sessions, want, asked);
  };
  { Ctx c, d; Answer a; c.prop.scope = &c.scope; c.scope.list = {IS_PASSWORD};
    step("first key in a password box", a, c, 1, 5000, PASSWORD, 1);
    step("same key handed over again", a, c, 1, 5000, PASSWORD, 1);
    step("next key soon after", a, c, 1, 5900, PASSWORD, 1);
    c.scope.list = {IS_DEFAULT};
    step("kind changed, answer still fresh", a, c, 1, 6000, PASSWORD, 1);
    step("kind changed, typing without a pause", a, c, 1, 6001, NONE, 2);
    c.scope.list = {IS_PASSWORD};
    a.forget();
    step("after Tab, no focus report", a, c, 1, 6050, PASSWORD, 3);
    c.scope.list = {IS_DEFAULT};
    step("focus moved, same text object", a, c, 2, 6060, NONE, 4);
    c.scope.list = {IS_PASSWORD}; a.forget();
    step("password again", a, c, 2, 6070, PASSWORD, 5);
    c.refuse = true;
    step("refused when asked again: last answer stands", a, c, 2, 7500, PASSWORD, 6);
    step("refused once more at the next key", a, c, 2, 7510, PASSWORD, 7);
    c.refuse = false; c.no_selection = true;
    step("no cursor is no answer: last answer stands", a, c, 2, 7520, PASSWORD, 8);
    step("another text: nothing carried over", a, d, 2, 7600, NONE, 1);
    d.mgr.disabled.state = 1;
    step("switched off while typing: seen at once", a, d, 2, 7650, KEYBOARD_OFF, 1);
    d.mgr.disabled.state = 0;
    step("switched on again: seen at once", a, d, 2, 7660, NONE, 1); }
  { Ctx c; Answer a; c.no_selection = true; c.prop.scope = &c.scope; c.scope.list = {IS_PASSWORD};
    step("no cursor yet: ordinary, not kept", a, c, 1, 100, NONE, 1);
    c.no_selection = false; step("cursor there at the next key", a, c, 1, 120, PASSWORD, 2);
    a = Answer(); c.refuse = true;
    step("switched off and on, then refused: nothing left over", a, c, 1, 140, NONE, 3); }
  { Ctx c; Answer a; step("before the clock turns over", a, c, 1, 0xFFFFFF00u, NONE, 1); step("just after it turned over", a, c, 1, 0x10u, NONE, 1); }
  // The program moves the focus, or asks about another text, while it answers.
  { Ctx c, d; Answer a; LONG moves = 1; c.prop.scope = &c.scope; c.scope.list = {IS_PASSWORD};
    c.meanwhile = [&] { moves = 2; };
    Reason got = a.reason(&c, 1, &n, moves, 100); c.meanwhile = nullptr;
    c.scope.list = {IS_DEFAULT};
    Reason then = a.reason(&c, 1, &n, moves, 110);
    all++; const bool ok = got == PASSWORD && then == NONE && c.sessions == 2; if (!ok) bad++;
    std::printf("%s  focus moved during the question: answer used once, not kept\n", ok ? "ok  " : "FAIL");
    a.forget(); c.scope.list = {IS_PASSWORD};
    c.meanwhile = [&] { c.meanwhile = nullptr; a.reason(&d, 1, &n, moves, 120); };
    got = a.reason(&c, 1, &n, moves, 120); then = a.reason(&d, 1, &n, moves, 130);
    all++; const bool ok2 = got == PASSWORD && then == NONE && d.sessions == 1; if (!ok2) bad++;
    std::printf("%s  another text asked during the question: its answer is not overwritten\n", ok2 ? "ok  " : "FAIL"); }
  { Answer a; const bool ok = !a.news(NONE) && a.news(PASSWORD) && !a.news(PASSWORD) && !a.news(PASSWORD) && a.news(NONE) && !a.news(NONE);
    all++; if (!ok) bad++; std::printf("%s  recorder: one line per change, none per key\n", ok ? "ok  " : "FAIL"); }
  std::printf("%d of %d right\n", all - bad, all);
  return bad != 0;
}
