#!/bin/bash
# Rohingya Phonetic Keyboard for Mac, App Store edition: the Mac side of the App Store app for iPhone and iPad.
# Run on a Mac with the Xcode command line tools and Rust:  bash build.sh
# Builds "build/Rohingya Phonetic Keyboard.app" for Apple silicon and Intel, inside Apple's App Sandbox.
# Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute.
#
# Without settings the app is signed for this Mac only (testing). For the App Store, the publisher sets, from his
# own Apple Developer account (nothing secret is stored here):
#   TEAM_ID=<team identifier>
#   SIGN_APP="Apple Distribution: <name> (<team>)"
#   SIGN_PKG="3rd Party Mac Developer Installer: <name> (<team>)"
#   PROFILE=<path of the Mac App Store provisioning profile of com.shofialom.rohingyakeyboard>
# and receives "build/Rohingya-Phonetic-Keyboard-<version>-<build>-mac-app-store.pkg" for upload with Transporter.
set -euo pipefail
umask 022
HERE=$(cd "$(dirname "$0")" && pwd)
cd "$HERE"
NAME="Rohingya Phonetic Keyboard"
EXECUTABLE=RohingyaPhoneticKeyboard
BUNDLE_ID=com.shofialom.rohingyakeyboard
APP="build/$NAME.app"
MINIMUM=12.0

rm -rf build
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" build/lib

# The typing engine, shared with every other edition, for both processors.
(
  cd ../desktop
  rustup target add aarch64-apple-darwin x86_64-apple-darwin >/dev/null
  cargo build --release -q -p rsk-desktop --target aarch64-apple-darwin
  cargo build --release -q -p rsk-desktop --target x86_64-apple-darwin
)
cp ../desktop/target/aarch64-apple-darwin/release/librsk_desktop.a build/lib/librsk_desktop-arm64.a
cp ../desktop/target/x86_64-apple-darwin/release/librsk_desktop.a build/lib/librsk_desktop-x86_64.a

for ARCH in arm64 x86_64; do
  swiftc -O -target "$ARCH-apple-macos$MINIMUM" -import-objc-header ../desktop/mac/rsk.h Sources/*.swift \
    "build/lib/librsk_desktop-$ARCH.a" -framework Cocoa -Xlinker -dead_strip -o "build/$EXECUTABLE-$ARCH"
done
lipo -create "build/$EXECUTABLE-arm64" "build/$EXECUTABLE-x86_64" -output "$APP/Contents/MacOS/$EXECUTABLE"

cp Info.plist "$APP/Contents/Info.plist"
printf 'APPL????' > "$APP/Contents/PkgInfo"
iconutil --convert icns --output "$APP/Contents/Resources/AppIcon.icns" AppIcon.iconset
cp ../desktop/fonts/RLISans-Regular.ttf "$APP/Contents/Resources/"
cp ../desktop/fonts/OFL.txt "$APP/Contents/Resources/RLISans-OFL.txt"

# Entitlements: the App Sandbox only. The App Store also wants the application and team identifiers.
ENTITLEMENTS=build/app.entitlements
cp RohingyaPhoneticKeyboard.entitlements "$ENTITLEMENTS"
if [ -n "${TEAM_ID:-}" ]; then
  /usr/libexec/PlistBuddy -c "Add :com.apple.application-identifier string $TEAM_ID.$BUNDLE_ID" \
    -c "Add :com.apple.developer.team-identifier string $TEAM_ID" "$ENTITLEMENTS"
fi
if [ -n "${PROFILE:-}" ]; then
  cp "$PROFILE" "$APP/Contents/embedded.provisionprofile"
fi

# Files under ~/Documents or ~/Desktop carry Finder attributes that codesign refuses: strip them first.
xattr -cr "$APP"
codesign --force --options runtime --timestamp=none --entitlements "$ENTITLEMENTS" --sign "${SIGN_APP:--}" "$APP"
codesign --verify --strict --verbose=2 "$APP"
echo "Built: $APP"

if [ -n "${SIGN_PKG:-}" ]; then
  VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" Info.plist)
  BUILD=$(/usr/libexec/PlistBuddy -c "Print :CFBundleVersion" Info.plist)
  PKG="build/Rohingya-Phonetic-Keyboard-$VERSION-$BUILD-mac-app-store.pkg"
  productbuild --component "$APP" /Applications --sign "$SIGN_PKG" "$PKG"
  echo "Built: $PKG"
fi
