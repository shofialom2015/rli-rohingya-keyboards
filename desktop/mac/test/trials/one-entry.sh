#!/bin/bash
# Can there be ONE "Rohingya Phonetic" in the keyboard list that also types in password mode?
# The plain layout is the entry a person sees. Measured here: the Sakin at Return in the layout, and whether the
# keyboard program (word suggestions) can stay out of the list and still be used behind that one entry.
# Runs on a test Mac after a build with trial copies of the layout and of Info.plist (see the workflow).
H=$(cd "$(dirname "$0")" && pwd)
swiftc -O "$H/trial.swift" -o /tmp/trial && swiftc -O "$H/box.swift" -o /tmp/box || exit 1
echo "MAC $(uname -m), macOS $(sw_vers -productVersion)"
LAYOUT=org.rohingyalanguageinstitute.keyboardlayout.rli-rohingya-phonetic
MODE=com.shofialom.inputmethod.RLIRohingyaPhonetic.Rohingya
n=0
picture() {
  { [ -n "$2" ] && cp "$2" "/tmp/$1.png" || screencapture -x "/tmp/$1.png"; } && sips -s format jpeg -s formatOptions 45 -Z 1100 "/tmp/$1.png" --out "/tmp/$1.jpg" >/dev/null &&
    { echo "PICTURE-BEGIN $1"; base64 -b 180 -i "/tmp/$1.jpg"; echo "PICTURE-END"; }
}
fresh() {
  n=$((n + 1)); echo "TRIAL $n $1 ($(date +%T))"
  pkill -x TextEdit; while pgrep -x TextEdit >/dev/null; do sleep 1; done
  [ -n "$2" ] || { /tmp/trial --select com.apple.keylayout.US; /tmp/trial --select com.apple.keylayout.ABC; sleep 2; }
  : > "/tmp/one-$n.txt"; open -a TextEdit "/tmp/one-$n.txt"; sleep 4
}
echo "STEP 1: the program, out of the list"
/tmp/trial --list; /tmp/trial --windows --press Allow | grep -E "Allow|PRESSED|no button"; sleep 4; /tmp/trial --list
pkill -x "System Settings"; sleep 2
fresh "menu with the program allowed"; /tmp/trial --picked 0 1 0 2 49; picture program-only
echo "STEP 2: the layout, switched on"
/tmp/trial --enable $LAYOUT.keylayout.RohingyaPhonetic; sleep 6
/tmp/trial --windows --press Allow | grep -E "Allow|PRESSED|no button"; sleep 4; /tmp/trial --list
pkill -x "System Settings"; sleep 2
fresh "the one entry"; /tmp/trial --picked 0 1 0 2 49; picture one-entry /tmp/menu.png
fresh "the one entry, Return, Delete"; /tmp/trial --picked 0 1 0 2 36 1 0 2 51 2 49
/tmp/box $LAYOUT
echo "STEP 3: the program chosen behind the one entry"
fresh "chosen by a tool, typed at once"; /tmp/trial "id:$MODE" 1 0 2
picture behind-at-once
fresh "chosen by a tool, app left and entered again"; /tmp/trial "id:$MODE" --leave 1 0
picture behind-entered-again
fresh "a new document while the program is chosen" keep; /tmp/trial --picked 9 1; picture behind-menu /tmp/menu.png
echo "STEP 4: password mode starts while the program is chosen"
/tmp/trial "id:$MODE" --leave 1
/tmp/trial --password-mode 600 & mode=$!; sleep 3
fresh "password mode" keep; /tmp/trial --picked 0 1 0 2 49
kill $mode; wait
exit 0
