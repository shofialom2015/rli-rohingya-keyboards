#!/bin/bash
# Signs one Windows file (exe/dll) with osslsigncode, then checks the signature.
# Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute. No secret is stored in this file.
#
# Certificate in a .pfx/.p12 file:      RLI_PFX=/path/cert.pfx  RLI_PFX_PASS_FILE=/path/password.txt
# Certificate on a token / HSM (PKCS#11): RLI_PKCS11_MODULE=/usr/lib/.../opensc-pkcs11.so
#                                         RLI_PKCS11_CERT=/path/cert.pem  RLI_PKCS11_KEY="pkcs11:object=..."
#                                         RLI_PKCS11_PIN_FILE=/path/pin.txt (optional)
# Timestamp (RFC 3161), so the signature stays valid after the certificate expires:
#                                         RLI_TIMESTAMP=http://timestamp.digicert.com (default)
set -euo pipefail
f="$1"
ts="${RLI_TIMESTAMP:-http://timestamp.digicert.com}"
common=(-h sha256 -n "Rohingya Phonetic Keyboard" -i "https://www.rohingyalanguageinstitute.org")
# RLI_TIMESTAMP=none is ONLY for offline tests: a release must always be timestamped.
if [ "$ts" = none ]; then echo "WARNING: no timestamp (test only)" >&2; else common+=(-ts "$ts"); fi
tmp="$f.signed"
if [ -n "${RLI_PFX:-}" ]; then
  osslsigncode sign "${common[@]}" -pkcs12 "$RLI_PFX" -readpass "${RLI_PFX_PASS_FILE:?set RLI_PFX_PASS_FILE}" -in "$f" -out "$tmp"
elif [ -n "${RLI_PKCS11_MODULE:-}" ]; then
  pin=(); [ -n "${RLI_PKCS11_PIN_FILE:-}" ] && pin=(-readpass "$RLI_PKCS11_PIN_FILE")
  osslsigncode sign "${common[@]}" -pkcs11module "$RLI_PKCS11_MODULE" -certs "${RLI_PKCS11_CERT:?}" -key "${RLI_PKCS11_KEY:?}" "${pin[@]}" -in "$f" -out "$tmp"
else
  echo "sign-osslsigncode.sh: set RLI_PFX or RLI_PKCS11_MODULE (see the top of this file)" >&2; exit 2
fi
mv -f "$tmp" "$f"
# A test certificate that does not chain to a trusted root is allowed only when asked for (RLI_SIGN_TEST=1).
if [ "${RLI_SIGN_TEST:-0}" = 1 ]; then osslsigncode verify -in "$f" -CAfile "${RLI_TEST_CA:?}" >/dev/null
else osslsigncode verify -in "$f" >/dev/null; fi
echo "signed: $f"
