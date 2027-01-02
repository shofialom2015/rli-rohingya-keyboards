#!/bin/bash
# What a person does after installing, on a test Mac: looks in the keyboard list, answers Apple's question, picks the
# keyboard from the keyboard menu with the mouse and types S A D space (Sakin is added) at once, without leaving the app.
H=$(cd "$(dirname "$0")" && pwd)
swiftc -O "$H/trial.swift" -o /tmp/trial || exit 1
echo "MAC $(uname -m), macOS $(sw_vers -productVersion), system protection: $(csrutil status)"
n=0
picture() {   # picture <name> [file]: the screen (or the file) as a small picture, printed in the log
  { [ -n "$2" ] && cp "$2" "/tmp/$1.png" || screencapture -x "/tmp/$1.png"; } && sips -s format jpeg -s formatOptions 45 -Z 1100 "/tmp/$1.png" --out "/tmp/$1.jpg" >/dev/null &&
    { echo "PICTURE-BEGIN $1"; base64 -b 180 -i "/tmp/$1.jpg"; echo "PICTURE-END"; }
}
fresh() {   # fresh <name>: an empty document in front, U.S. selected
  n=$((n + 1)); echo "TRIAL $n $1 ($(date +%T))"
  pkill -x TextEdit; while pgrep -x TextEdit >/dev/null; do sleep 1; done
  /tmp/trial --select com.apple.keylayout.US; /tmp/trial --select com.apple.keylayout.ABC; sleep 2
  : > "/tmp/trial-$n.txt"; open -a TextEdit "/tmp/trial-$n.txt"; sleep 4
}
echo "STEP 1: straight after installing"
/tmp/trial --list; /tmp/trial --windows; picture after-installing
echo "STEP 2: Apple's question is answered"
/tmp/trial --windows --press Allow | tail -1; sleep 4
/tmp/trial --list; picture after-allow
pkill -x "System Settings"; sleep 2
echo "STEP 3: picked from the keyboard menu with the mouse, typed at once"
for r in 1 2 3 4 5; do fresh "picked $r"; /tmp/trial --picked 0 1 0 2 49; done
picture menu /tmp/menu.png; picture picked
echo "STEP 4: the same in password mode"
/tmp/trial --password-mode 600 & mode=$!; sleep 2
fresh "password mode"; /tmp/trial --picked 0 1 0 2 49; picture password-menu /tmp/menu.png
kill $mode; wait
fresh "after password mode"; /tmp/trial --picked 0 1 0 2 49
echo "STEP 5: the plain layout as well, typed in both modes"
/tmp/trial --enable org.rohingyalanguageinstitute.keyboardlayout.rli-rohingya-phonetic.keylayout.RohingyaPhonetic; sleep 6
/tmp/trial --windows --press Allow | grep -E "Allow|PRESSED|no button"; sleep 4; /tmp/trial --list
pkill -x "System Settings"; sleep 2
for entry in 0 1; do
  fresh "both on, entry $entry"; /tmp/trial --picked $entry 1 0 2 49
done
/tmp/trial --password-mode 600 & mode=$!; sleep 2
for entry in 0 1; do
  fresh "both on, entry $entry, password mode"; /tmp/trial --picked $entry 1 0 2 49
done
picture both-menu /tmp/menu.png
kill $mode; wait
exit 0
