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
#   WORDS=<path of the suggestion word list, which is not part of this repository>
# all four signing settings together, and receives
# "build/Rohingya-Phonetic-Keyboard-<version>-<build>-mac-app-store.pkg" for upload with Transporter.
# ENGINE_LIBS=<folder> takes the engine already built (librsk_desktop-arm64.a and librsk_desktop-x86_64.a, with the
# word list inside) instead of building it here; Rust and WORDS are then not needed.
# BUILD_NUMBER=<n> sets the build number of the upload (each upload of one version needs a higher one).
#
# TEST_BUILD=1 adds the automatic checks (Tests/) to the program. Such a build is never sent to the App Store.
set -euo pipefail
umask 022
HERE=$(cd "$(dirname "$0")" && pwd)
cd "$HERE"
NAME="Rohingya Phonetic Keyboard"
EXECUTABLE=RohingyaPhoneticKeyboard
BUNDLE_ID=com.shofialom.rohingyakeyboard
APP="build/$NAME.app"
MINIMUM=12.0
WORD_LIST=../engine-rust/rsk-core/data/words.txt

# The App Store build needs every signing setting and the word list; a half-set build is refused before it starts.
STORE=0
if [ -n "${TEAM_ID:-}${SIGN_APP:-}${SIGN_PKG:-}${PROFILE:-}" ]; then
  STORE=1
  REQUIRED="TEAM_ID SIGN_APP SIGN_PKG PROFILE"
  if [ -z "${ENGINE_LIBS:-}" ]; then REQUIRED="$REQUIRED WORDS"; fi
  for SETTING in $REQUIRED; do
    if [ -z "${!SETTING:-}" ]; then
      echo "The App Store build needs $SETTING (see the top of this file)." >&2
      exit 1
    fi
  done
  if [ ! -f "$PROFILE" ]; then
    echo "The provisioning profile $PROFILE was not found (give its full path)." >&2
    exit 1
  fi
  if [ -n "${TEST_BUILD:-}" ]; then
    echo "A build with the automatic checks (TEST_BUILD) is not signed for the App Store." >&2
    exit 1
  fi
fi
if [ -n "${ENGINE_LIBS:-}" ]; then
  for ARCH in arm64 x86_64; do
    if [ ! -s "$ENGINE_LIBS/librsk_desktop-$ARCH.a" ]; then
      echo "ENGINE_LIBS: $ENGINE_LIBS/librsk_desktop-$ARCH.a was not found." >&2
      exit 1
    fi
  done
  ENGINE_LIBS=$(cd "$ENGINE_LIBS" && pwd)
elif [ -n "${WORDS:-}" ]; then
  if [ ! -s "$WORDS" ]; then
    echo "The word list $WORDS is missing or empty." >&2
    exit 1
  fi
  if [ -e build-words-before ]; then
    echo "An earlier build was interrupted: restore $WORD_LIST from mac-app/build-words-before, then delete that file." >&2
    exit 1
  fi
  # The word list is built into the engine and leaves no copy behind in the source folder.
  cp "$WORD_LIST" build-words-before
  trap 'cp build-words-before "$WORD_LIST"; rm -f build-words-before' EXIT
  cp "$WORDS" "$WORD_LIST"
fi

rm -rf build
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources" build/lib

# The typing engine, shared with every other edition, for both processors.
if [ -n "${ENGINE_LIBS:-}" ]; then
  cp "$ENGINE_LIBS/librsk_desktop-arm64.a" "$ENGINE_LIBS/librsk_desktop-x86_64.a" build/lib/
else
(
  cd ../desktop
  rustup target add aarch64-apple-darwin x86_64-apple-darwin >/dev/null
  cargo build --release --locked -q -p rsk-desktop --target aarch64-apple-darwin
  cargo build --release --locked -q -p rsk-desktop --target x86_64-apple-darwin
)
cp ../desktop/target/aarch64-apple-darwin/release/librsk_desktop.a build/lib/librsk_desktop-arm64.a
cp ../desktop/target/x86_64-apple-darwin/release/librsk_desktop.a build/lib/librsk_desktop-x86_64.a
fi

SOURCES=(Sources/*.swift)
FLAGS=()
if [ -n "${TEST_BUILD:-}" ]; then
  SOURCES+=(Tests/*.swift)
  FLAGS+=(-D TESTING)
fi
for ARCH in arm64 x86_64; do
  swiftc -O -target "$ARCH-apple-macos$MINIMUM" -import-objc-header ../desktop/mac/rsk.h \
    ${FLAGS[@]+"${FLAGS[@]}"} "${SOURCES[@]}" "build/lib/librsk_desktop-$ARCH.a" \
    -framework Cocoa -Xlinker -dead_strip -o "build/$EXECUTABLE-$ARCH"
done
/usr/bin/lipo -create "build/$EXECUTABLE-arm64" "build/$EXECUTABLE-x86_64" -output "$APP/Contents/MacOS/$EXECUTABLE"

cp Info.plist "$APP/Contents/Info.plist"
if [ -n "${BUILD_NUMBER:-}" ]; then
  /usr/libexec/PlistBuddy -c "Set :CFBundleVersion $BUILD_NUMBER" "$APP/Contents/Info.plist"
fi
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
  chmod 644 "$APP/Contents/embedded.provisionprofile"
fi

# Files under ~/Documents or ~/Desktop carry Finder attributes that codesign refuses: strip them first.
xattr -cr "$APP"
codesign --force --options runtime --timestamp=none --entitlements "$ENTITLEMENTS" --sign "${SIGN_APP:--}" "$APP"
codesign --verify --strict --verbose=2 "$APP"
echo "Built: $APP"

if [ "$STORE" = 1 ]; then
  VERSION=$(/usr/libexec/PlistBuddy -c "Print :CFBundleShortVersionString" "$APP/Contents/Info.plist")
  BUILD=$(/usr/libexec/PlistBuddy -c "Print :CFBundleVersion" "$APP/Contents/Info.plist")
  PKG="build/Rohingya-Phonetic-Keyboard-$VERSION-$BUILD-mac-app-store.pkg"
  productbuild --component "$APP" /Applications --sign "$SIGN_PKG" "$PKG"
  echo "Built: $PKG"
fi
