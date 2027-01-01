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
want=$(cat "$SRC/version" 2>/dev/null)
[ -n "$want" ] || exit 0
if [ "$(cat "$MARK" 2>/dev/null)" != "$want" ]; then
  mkdir -p "$HOME/Library/Input Methods" "$HOME/Library/Keyboard Layouts" "$(dirname "$MARK")" || exit 0
  # An earlier copy of this keyboard in the person's folder, under either of its names, goes first.
  for old in "$APP" "$HOME/Library/Input Methods/RLI Rohingya Phonetic.app"; do
    pkill -f "$old/$PROGRAM" 2>/dev/null
    rm -rf "$old"
  done
  rm -rf "$LAYOUT"
  ditto -x -k "$SRC/keyboard.zip" "$HOME/Library/Input Methods" || exit 0
  ditto -x -k "$SRC/layout.zip" "$HOME/Library/Keyboard Layouts" || exit 0
  defaults delete com.shofialom.inputmethod.RLIRohingyaPhonetic TurnedOnForCopy >/dev/null 2>&1
  printf '%s\n' "$want" > "$MARK"
fi
[ -x "$APP/$PROGRAM" ] && exec "$APP/$PROGRAM" --enable-once
exit 0
