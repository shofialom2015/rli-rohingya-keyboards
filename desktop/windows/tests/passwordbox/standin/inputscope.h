// The kinds of text, with the values of the Windows SDK inputscope.h.
#pragma once
#include "windows.h"
enum InputScope { IS_DEFAULT = 0, IS_URL = 1, IS_EMAIL_SMTPEMAILADDRESS = 5, IS_NUMBER = 29, IS_PASSWORD = 31, IS_TELEPHONE_FULLTELEPHONENUMBER = 32,
                  IS_SEARCH = 50, IS_PRIVATE = 61, IS_NUMERIC_PASSWORD = 63, IS_NUMERIC_PIN = 64, IS_ALPHANUMERIC_PIN = 65, IS_ALPHANUMERIC_PIN_SET = 66 };
struct ITfInputScope : IUnknown { virtual HRESULT GetInputScopes(InputScope **, UINT *) = 0; };
