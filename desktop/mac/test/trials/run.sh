#!/bin/bash
# What a person does after installing, on a test Mac: looks in the keyboard list, answers Apple's question, picks the
# keyboard with Control+Space and types S A D space (Sakin is added) at once, without leaving the app.
H=$(cd "$(dirname "$0")" && pwd)
swiftc -O "$H/trial.swift" -o /tmp/trial || exit 1
echo "MAC $(uname -m), macOS $(sw_vers -productVersion), system protection: $(csrutil status)"
n=0
picture() {   # the screen as a small picture, printed in the log
  screencapture -x "/tmp/$1.png" && sips -s format jpeg -s formatOptions 45 -Z 1100 "/tmp/$1.png" --out "/tmp/$1.jpg" >/dev/null &&
    { echo "PICTURE-BEGIN $1"; base64 -b 180 -i "/tmp/$1.jpg"; echo "PICTURE-END"; }
}
fresh() {   # fresh <name>: an empty document in front, U.S. selected
  n=$((n + 1)); echo "TRIAL $n $1"
  pkill -x TextEdit; while pgrep -x TextEdit >/dev/null; do sleep 1; done
  /tmp/trial --select com.apple.keylayout.US; sleep 2
  : > "/tmp/trial-$n.txt"; open -a TextEdit "/tmp/trial-$n.txt"; sleep 4
}
echo "STEP 1: straight after installing"
/tmp/trial --list; /tmp/trial --windows; picture after-installing
echo "STEP 2: Apple's question is answered"
/tmp/trial --windows --press Allow | tail -1; sleep 4
/tmp/trial --list; picture after-allow
pkill -x "System Settings"; sleep 2
echo "STEP 3: picked with Control+Space, typed at once"
for r in 1 2 3 4 5; do fresh "picked $r"; /tmp/trial --picked 1 0 2 49; done
picture picked
echo "STEP 4: the same in password mode"
/tmp/trial --password-mode 60 & sleep 2
fresh "password mode"; /tmp/trial --picked 1 0 2 49; picture password-mode
wait
fresh "after password mode"; /tmp/trial --picked 1 0 2 49
exit 0
