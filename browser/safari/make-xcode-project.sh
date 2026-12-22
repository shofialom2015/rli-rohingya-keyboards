#!/bin/bash
# Makes the Safari version (Mac, iPhone and iPad) of RLI Rohingya Phonetic as an Xcode project.
# Run on a Mac with Xcode installed:  bash make-xcode-project.sh
# Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute.
set -e
HERE="$(cd "$(dirname "$0")" && pwd)"
SRC="$HERE/../dist/safari"
OUT="$HERE/xcode"
if [ ! -f "$SRC/manifest.json" ]; then
  echo "dist/safari is missing. Run python3 tools/gen.py and python3 tools/build.py first."; exit 1
fi
rm -rf "$OUT"
xcrun safari-web-extension-converter "$SRC" \
  --project-location "$OUT" \
  --app-name "RLI Rohingya Phonetic" \
  --bundle-identifier "com.shofialom.rliphonetic.safari" \
  --swift --no-open --no-prompt --force
echo
echo "Done. Open $OUT/RLI Rohingya Phonetic/RLI Rohingya Phonetic.xcodeproj in Xcode,"
echo "choose your Apple developer team under Signing & Capabilities for every target, then Product > Run."
