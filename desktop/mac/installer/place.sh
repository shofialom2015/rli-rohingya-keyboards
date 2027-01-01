#!/bin/sh
# Rohingya Phonetic Keyboard: puts the keyboard into the Library folder of the person signed in and asks macOS to
# switch it on. macOS keeps a keyboard of the person's own Library in its list through every refresh (measured on
# macOS 26.5, 1 Jan 2027: a copy in the Mac-wide Library dropped out of the running session). Runs straight after
# installing and at sign-in; does its work once for each installed version and each person.
# Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute.
NAME="Rohingya Phonetic Keyboard"
SRC="/Library/Application Support/$NAME"
APP="$HOME/Library/Input Methods/$NAME.app"
LAYOUT="$HOME/Library/Keyboard Layouts/$NAME.bundle"
MARK="$HOME/Library/Application Support/$NAME/installed"
PROGRAM="Contents/MacOS/RLIRohingyaPhonetic"
[ -n "$HOME" ] && [ "$(id -u)" != 0 ] || exit 0
want=$(cat "$SRC/version" 2>/dev/null)
[ -n "$want" ] || exit 0
if [ "$(cat "$MARK" 2>/dev/null)" != "$want" ]; then
  STAGE="$(dirname "$MARK")/incoming"
  mkdir -p "$HOME/Library/Input Methods" "$HOME/Library/Keyboard Layouts" "$(dirname "$MARK")" || exit 0
  # The new copy is unpacked beside the mark first; the keyboard in use is only replaced once that went well.
  rm -rf "$STAGE"
  mkdir "$STAGE" && : >> "$MARK" || exit 0
  if ! ditto -x -k "$SRC/keyboard.zip" "$STAGE" || ! ditto -x -k "$SRC/layout.zip" "$STAGE" ||
     [ ! -x "$STAGE/$NAME.app/$PROGRAM" ] || [ ! -d "$STAGE/$NAME.bundle" ]; then
    rm -rf "$STAGE"
    exit 0
  fi
  # An earlier copy of this keyboard in the person's folder, under either of its names, makes room.
  for old in "$APP" "$HOME/Library/Input Methods/RLI Rohingya Phonetic.app"; do
    pkill -f "$old/$PROGRAM" 2>/dev/null
    rm -rf "$old"
  done
  rm -rf "$LAYOUT"
  mv "$STAGE/$NAME.app" "$APP" && mv "$STAGE/$NAME.bundle" "$LAYOUT" || exit 0
  rm -rf "$STAGE"
  printf '%s\n' "$want" > "$MARK" || exit 0
  defaults delete com.shofialom.inputmethod.RLIRohingyaPhonetic TurnedOnForCopy >/dev/null 2>&1
fi
[ -x "$APP/$PROGRAM" ] && exec "$APP/$PROGRAM" --enable-once
exit 0
