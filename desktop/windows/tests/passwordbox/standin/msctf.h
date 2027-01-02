// The text framework interfaces passwordbox.h uses, reduced to the calls it makes.
#pragma once
#include "windows.h"
typedef DWORD TfEditCookie, TfClientId;
static const IID IID_ITfCompartmentMgr = {1, 0, 0, {0}}, IID_ITfEditSession = {2, 0, 0, {0}};
static const GUID GUID_COMPARTMENT_KEYBOARD_DISABLED = {3, 0, 0, {0}}, GUID_COMPARTMENT_EMPTYCONTEXT = {4, 0, 0, {0}};
enum { TF_ES_SYNC = 1, TF_ES_READ = 2 };
#define TF_DEFAULT_SELECTION ((ULONG)-1)
struct ITfRange : IUnknown {};
struct TF_SELECTION { ITfRange *range; int style; };
struct ITfEditSession : IUnknown { virtual HRESULT DoEditSession(TfEditCookie) = 0; };
struct ITfCompartment : IUnknown { virtual HRESULT GetValue(VARIANT *) = 0; };
struct ITfCompartmentMgr : IUnknown { virtual HRESULT GetCompartment(REFGUID, ITfCompartment **) = 0; };
struct ITfReadOnlyProperty : IUnknown { virtual HRESULT GetValue(TfEditCookie, ITfRange *, VARIANT *) = 0; };
struct ITfContext : IUnknown {
  virtual HRESULT RequestEditSession(TfClientId, ITfEditSession *, DWORD, HRESULT *) = 0;
  virtual HRESULT GetSelection(TfEditCookie, ULONG, ULONG, TF_SELECTION *, ULONG *) = 0;
  virtual HRESULT GetAppProperty(REFGUID, ITfReadOnlyProperty **) = 0;
};
