#!/bin/bash
# Rohingya Phonetic Keyboard for Mac. Run on a Mac with the Xcode command line tools:  bash build-mac.sh
# Builds the input method "Rohingya Phonetic Keyboard.app" (automatic Sakin, Rust engine, Apple silicon + Intel),
# then one installer package "Rohingya-Phonetic-Keyboard-2.0.21-macOS.pkg" that also carries the plain
# keyboard layout bundle and the font. Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute.
#
# Optional signing (his own Apple Developer account; nothing secret is stored here):
#   SIGN_APP="Developer ID Application: <name> (<team>)"  SIGN_PKG="Developer ID Installer: <name> (<team>)"
#   NOTARY_PROFILE=<keychain profile made once with: xcrun notarytool store-credentials>
#   --no-install  only build, do not install for this user
set -e
umask 022
H=$(cd "$(dirname "$0")" && pwd); cd "$H"
V=2.0.21; NAME="Rohingya Phonetic Keyboard"; APP="build/$NAME.app"
OLD_NAME="RLI Rohingya Phonetic"     # the name up to 2.0.19: its copy is removed, so the keyboard is never listed twice
rm -rf build; mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
# Rust engine for both processors
if [ ! -f lib/librsk_desktop-arm64.a ]; then
  (cd .. && rustup target add aarch64-apple-darwin x86_64-apple-darwin >/dev/null &&
   cargo build --release -q -p rsk-desktop --target aarch64-apple-darwin &&
   cargo build --release -q -p rsk-desktop --target x86_64-apple-darwin)
  mkdir -p lib
  cp ../target/aarch64-apple-darwin/release/librsk_desktop.a lib/librsk_desktop-arm64.a
  cp ../target/x86_64-apple-darwin/release/librsk_desktop.a lib/librsk_desktop-x86_64.a
fi
for A in arm64 x86_64; do
  swiftc -O -target $A-apple-macos11.0 -import-objc-header rsk.h main.swift InputController.swift \
    lib/librsk_desktop-$A.a -framework Cocoa -framework InputMethodKit -o build/RLIRohingyaPhonetic-$A
done
lipo -create build/RLIRohingyaPhonetic-arm64 build/RLIRohingyaPhonetic-x86_64 -output "$APP/Contents/MacOS/RLIRohingyaPhonetic"
cp Info.plist "$APP/Contents/"
cp rli.icns menu-icon.tiff "$APP/Contents/Resources/"
cp -R en.lproj "$APP/Contents/Resources/"     # the name the input menu shows for the keyboard
# Files under ~/Documents or ~/Desktop get Finder/File Provider extended attributes, which codesign refuses
# ("resource fork, Finder information, or similar detritus not allowed"): strip them first.
xattr -cr "$APP"
codesign --force --deep --options runtime --timestamp --sign "${SIGN_APP:--}" "$APP"

# Installer package. The keyboard and its plain layout (whose keys the Keyboard Viewer draws) travel as archives
# and are put into each person's own Library by installer/place.sh; the font is for all users.
ROOT=build/pkgroot
SUPPORT="$ROOT/Library/Application Support/$NAME"
rm -rf "$ROOT"; mkdir -p "$SUPPORT" "$ROOT/Library/Fonts" "$ROOT/Library/LaunchAgents"
ditto -c -k --norsrc --noextattr --keepParent "$APP" "$SUPPORT/keyboard.zip"
ditto -c -k --norsrc --noextattr --keepParent "keylayout/$NAME.bundle" "$SUPPORT/layout.zip"
echo "$V $(shasum -a 256 "$SUPPORT/keyboard.zip" | cut -c1-16)" > "$SUPPORT/version"
cp installer/place.sh "$SUPPORT/place.sh"; chmod 755 "$SUPPORT/place.sh"
cp ../fonts/RLISans-Regular.ttf "$ROOT/Library/Fonts/"   # see ../fonts/SOURCE.md
# Runs place.sh for each person of this Mac: straight after installing and at sign-in.
cp installer/com.shofialom.RLIRohingyaPhonetic.enable.plist "$ROOT/Library/LaunchAgents/"
chmod 644 "$ROOT/Library/LaunchAgents/com.shofialom.RLIRohingyaPhonetic.enable.plist"
PKG="build/Rohingya-Phonetic-Keyboard-$V-macOS.pkg"
# 1. component package, 2. installer with the RLI logo, welcome and finish pages (installer/)
xattr -cr "$ROOT"   # no Finder marks in the package
pkgbuild --root "$ROOT" --identifier com.shofialom.pkg.RLIRohingyaPhonetic --version $V \
  --install-location / --scripts installer/scripts build/component.pkg   # postinstall starts place.sh
productbuild --distribution installer/distribution.xml --resources installer --package-path build \
  ${SIGN_PKG:+--sign "$SIGN_PKG"} "$PKG"
if [ -n "${NOTARY_PROFILE:-}" ]; then
  xcrun notarytool submit "$PKG" --keychain-profile "$NOTARY_PROFILE" --wait
  xcrun stapler staple "$PKG"
fi
echo "Built: $APP and $PKG"
if [ "${1:-}" != "--no-install" ]; then
  mkdir -p ~/Library/Input\ Methods ~/Library/Keyboard\ Layouts ~/Library/Fonts
  pkill -f "RLIRohingyaPhonetic" 2>/dev/null || true
  rm -rf ~/Library/Input\ Methods/"$NAME.app" ~/Library/Input\ Methods/"$OLD_NAME.app"; cp -R "$APP" ~/Library/Input\ Methods/
  rm -rf ~/Library/Keyboard\ Layouts/"$NAME.bundle"; cp -R "keylayout/$NAME.bundle" ~/Library/Keyboard\ Layouts/
  # Installed here by 2.0.0-2.0.8, replaced by RLI Sans.
  rm -f ~/Library/Fonts/NotoSansHanifiRohingya-Regular.ttf ~/Library/Fonts/NotoSansHanifiRohingya-Bold.ttf
  cp ../fonts/RLISans-Regular.ttf ~/Library/Fonts/
  "$HOME/Library/Input Methods/$NAME.app/Contents/MacOS/RLIRohingyaPhonetic" --enable &&
    echo "Installed for this user and switched on: choose Rohingya Phonetic in the input menu (top right)." ||
    echo "Installed for this user. macOS may ask to allow it; otherwise add it in System Settings, Keyboard, Text Input."
fi
