#!/bin/bash
# Rohingya Phonetic Keyboard for Mac: builds the installer, signs it with the Developer ID certificates of this
# Mac's keychain, has Apple check it (notarisation), attaches Apple's ticket and verifies the result.
# Run on a Mac with Xcode, from this folder or from the top of the signing kit:  bash sign-mac.sh
# Needs, once, on this Mac (nothing secret is stored in this kit):
#   1. the certificates "Developer ID Application" and "Developer ID Installer"
#      (Xcode > Settings > Accounts > Manage Certificates > +)
#   2. a notary profile:  xcrun notarytool store-credentials RohingyaKeyboard --apple-id <Apple ID> --team-id <team>
#      (it asks for an app-specific password made at account.apple.com; typed there, kept in the keychain)
# Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute.
set -e
cd "$(dirname "$0")"; [ -d desktop/mac ] && cd desktop/mac
PROFILE=${NOTARY_PROFILE:-RohingyaKeyboard}
APP_ID=$(security find-identity -v -p codesigning | sed -n 's/.*"\(Developer ID Application: [^"]*\)".*/\1/p' | head -1)
PKG_ID=$(security find-identity -v | sed -n 's/.*"\(Developer ID Installer: [^"]*\)".*/\1/p' | head -1)
if [ -z "$APP_ID" ] || [ -z "$PKG_ID" ]; then
  echo "MISSING: Developer ID Application = '${APP_ID:-none}', Developer ID Installer = '${PKG_ID:-none}'."
  echo "Add them in Xcode > Settings > Accounts > Manage Certificates, then run this again."
  exit 2
fi
if ! xcrun notarytool history --keychain-profile "$PROFILE" >/dev/null 2>&1; then
  echo "MISSING: notary profile '$PROFILE'. Make it once with:"
  echo "  xcrun notarytool store-credentials $PROFILE --apple-id <Apple ID> --team-id <team>"
  exit 3
fi
echo "Signing as: $APP_ID / $PKG_ID"
SIGN_APP="$APP_ID" SIGN_PKG="$PKG_ID" NOTARY_PROFILE="$PROFILE" bash build-mac.sh --no-install
PKG=$(ls build/Rohingya-Phonetic-Keyboard-*-macOS.pkg)
codesign --verify --deep --strict --verbose=2 "build/Rohingya Phonetic Keyboard.app"
# The copy people receive travels inside the package as an archive: that copy is checked as well.
CHECK=$(mktemp -d)
ditto -x -k "build/pkgroot/Library/Application Support/Rohingya Phonetic Keyboard/keyboard.zip" "$CHECK"
codesign --verify --deep --strict --verbose=2 "$CHECK/Rohingya Phonetic Keyboard.app"
pkgutil --check-signature "$PKG"
xcrun stapler validate "$PKG"
spctl --assess --type install -vv "$PKG"       # must say: accepted, source=Notarized Developer ID
(cd build && zip -q "$(basename "$PKG" .pkg).zip" "$(basename "$PKG")")
shasum -a 256 "$PKG" "${PKG%.pkg}.zip"
echo "DONE: $PKG is signed, notarised and stapled."
