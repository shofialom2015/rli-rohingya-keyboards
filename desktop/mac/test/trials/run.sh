#!/bin/bash
# Typing trials on a test Mac; every trial starts from U.S. in a fresh document.
H=$(cd "$(dirname "$0")" && pwd)
PLAIN=org.rohingyalanguageinstitute.keyboardlayout.rli-rohingya-phonetic
MODE=com.shofialom.inputmethod.RLIRohingyaPhonetic.Rohingya
swiftc -O "$H/trial.swift" -o /tmp/trial || exit 1
n=0
trial() {
  local name=$1; shift; n=$((n + 1))
  pkill -x TextEdit; while pgrep -x TextEdit >/dev/null; do sleep 1; done
  /tmp/trial --select com.apple.keylayout.US; sleep 2
  : > "/tmp/trial-$n.txt"; open -a TextEdit "/tmp/trial-$n.txt"; sleep 4
  echo "TRIAL $n $name"; /tmp/trial "$@"
}
/tmp/trial --list
trial "U.S." id:com.apple.keylayout.US 1 0 2
trial "Apple Arabic" id:com.apple.keylayout.Arabic 1 0 2
trial "Apple Hanifi Rohingya" id:com.apple.keylayout.Hanifi-Rohingya-QWERTY 1 0 2
for i in 0 1 2; do
  trial "our plain layout, list entry $i" "layout:$PLAIN#$i" 1 0 2 49
  trial "our plain layout, list entry $i, app left and entered again" "layout:$PLAIN#$i" --leave 1 0 2 49
done
for r in 1 2 3; do
  trial "Apple Pinyin $r" id:com.apple.inputmethod.SCIM.ITABC 45 34 49
  trial "Apple Pinyin $r, left and entered again" id:com.apple.inputmethod.SCIM.ITABC --leave 45 34 49
  trial "our full keyboard $r" id:$MODE 1 0 2 49
  trial "our full keyboard $r, left and entered again" id:$MODE --leave 1 0 2 49
done
# Last, because a layout file macOS cannot read stops every program that lists keyboards.
python3 "$H/stateless.py" "$H/../../keylayout/Rohingya Phonetic Keyboard.bundle" "$HOME/Library/Keyboard Layouts/Rohingya Trial.bundle"
sleep 3; /tmp/trial --list
trial "plain layout without states, entry 0" "layout:org.rohingyalanguageinstitute.keyboardlayout.trial#0" 1 0 2 49
trial "plain layout without states, entry 1" "layout:org.rohingyalanguageinstitute.keyboardlayout.trial#1" 1 0 2 49
