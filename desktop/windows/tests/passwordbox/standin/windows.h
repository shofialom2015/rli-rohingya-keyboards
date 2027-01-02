// The few Windows declarations passwordbox.h needs, so that its decision can be tested without Windows.
#pragma once
#include <cstdint>
#include <cstdlib>
#include <cstring>
typedef int32_t LONG; typedef uint32_t ULONG, DWORD, UINT; typedef int32_t HRESULT; typedef int BOOL;
struct GUID { uint32_t a; uint16_t b, c; uint8_t d[8]; };
typedef GUID IID; typedef const GUID &REFGUID; typedef const GUID &REFIID;
inline bool IsEqualIID(REFIID x, REFIID y) { return std::memcmp(&x, &y, sizeof(GUID)) == 0; }
inline bool operator==(const GUID &x, const GUID &y) { return IsEqualIID(x, y); }
inline bool operator!=(const GUID &x, const GUID &y) { return !IsEqualIID(x, y); }
#define STDMETHODIMP HRESULT
#define STDMETHODIMP_(t) t
#define S_OK 0
#define S_FALSE 1
#define E_FAIL ((HRESULT)0x80004005)
#define E_POINTER ((HRESULT)0x80004003)
#define E_NOINTERFACE ((HRESULT)0x80004002)
#define TF_E_SYNCHRONOUS ((HRESULT)0x80040208)
#define SUCCEEDED(h) ((HRESULT)(h) >= 0)
#define FAILED(h) ((HRESULT)(h) < 0)
inline LONG InterlockedIncrement(LONG *n) { return ++*n; }
inline LONG InterlockedDecrement(LONG *n) { return --*n; }
static const IID IID_IUnknown = {0, 0, 0, {0xc0, 0, 0, 0, 0, 0, 0, 0x46}};
struct IUnknown {
  virtual HRESULT QueryInterface(REFIID, void **) = 0;
  virtual ULONG AddRef() = 0;
  virtual ULONG Release() = 0;
};
enum { VT_EMPTY = 0, VT_I4 = 3, VT_UNKNOWN = 13 };
struct VARIANT { int vt; LONG lVal; IUnknown *punkVal; };
inline void VariantInit(VARIANT *v) { *v = {VT_EMPTY, 0, nullptr}; }
inline void VariantClear(VARIANT *v) { if (v->vt == VT_UNKNOWN && v->punkVal) v->punkVal->Release(); VariantInit(v); }
extern int g_blocks;                                    // memory handed out and not given back
inline void *CoTaskMemAlloc(size_t n) { g_blocks++; return std::malloc(n); }
inline void CoTaskMemFree(void *p) { if (p) g_blocks--; std::free(p); }
