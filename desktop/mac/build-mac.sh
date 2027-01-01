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

# Installer package: input method + font, for all users.
# The plain layout bundle is in the package too: it is the part macOS lets an installer switch on, so the keyboard is
# in the person's list straight after installing (see main.swift, TurnOn).
ROOT=build/pkgroot
rm -rf "$ROOT"; mkdir -p "$ROOT/Library/Input Methods" "$ROOT/Library/Fonts" "$ROOT/Library/LaunchAgents" "$ROOT/Library/Keyboard Layouts"
ditto --norsrc --noextattr "keylayout/$NAME.bundle" "$ROOT/Library/Keyboard Layouts/$NAME.bundle"
ditto --norsrc --noextattr "$APP" "$ROOT/Library/Input Methods/$NAME.app"
cp ../fonts/RLISans-Regular.ttf "$ROOT/Library/Fonts/"   # see ../fonts/SOURCE.md
# Turns the keyboard on for each person of this Mac, once: straight after installing and at sign-in.
cp installer/com.shofialom.RLIRohingyaPhonetic.enable.plist "$ROOT/Library/LaunchAgents/"
chmod 644 "$ROOT/Library/LaunchAgents/com.shofialom.RLIRohingyaPhonetic.enable.plist"
PKG="build/Rohingya-Phonetic-Keyboard-$V-macOS.pkg"
# 1. component package, 2. installer with the RLI logo, welcome and finish pages (installer/)
# The keyboard is installed where this package says, not where macOS finds an earlier copy of it: an upgrade
# from "RLI Rohingya Phonetic.app" would otherwise keep the old name (measured on macOS 26, 29 Dec 2026).
xattr -cr "$ROOT"   # no Finder marks in the package
pkgbuild --analyze --root "$ROOT" build/component.plist >/dev/null
for i in 0 1; do plutil -replace $i.BundleIsRelocatable -bool NO build/component.plist; done   # the program and the layout
if grep -A1 BundleIsRelocatable build/component.plist | grep -q true; then echo "a bundle is still relocatable"; exit 1; fi
pkgbuild --root "$ROOT" --component-plist build/component.plist --identifier com.shofialom.pkg.RLIRohingyaPhonetic --version $V \
  --install-location / --scripts installer/scripts build/component.pkg   # postinstall starts the turning on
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
  # Installed here by 2.0.0-2.0.8, replaced by RLI Sans.
  rm -f ~/Library/Fonts/NotoSansHanifiRohingya-Regular.ttf ~/Library/Fonts/NotoSansHanifiRohingya-Bold.ttf
  cp ../fonts/RLISans-Regular.ttf ~/Library/Fonts/
  "$HOME/Library/Input Methods/$NAME.app/Contents/MacOS/RLIRohingyaPhonetic" --enable &&
    echo "Installed for this user and turned on: choose $NAME in the input menu (top right)." ||
    echo "Installed for this user. If it is not in the input menu yet, log out and in once."
fi
