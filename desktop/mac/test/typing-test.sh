#!/bin/bash
# Real typing through macOS: the installed keyboard is selected, four keys are pressed in TextEdit and the saved
# text is read back. First the same keys with the U.S. layout, which shows that this machine lets the test press keys.
# Usage: bash test/typing-test.sh      (after the installer package has run for this user)
set -u
H=$(cd "$(dirname "$0")" && pwd)
MODE=com.shofialom.inputmethod.RLIRohingyaPhonetic.Rohingya
swiftc -O "$H/type-keys.swift" -o /tmp/type-keys || exit 1
START=$(date "+%Y-%m-%d %H:%M:%S")
fail=0

run() {   # run <input source id> <file>
  : > "$2"
  open -a TextEdit "$2"; sleep 6
  date "+%H:%M:%S keys start"
  /tmp/type-keys "$1"; echo "type-keys exit: $?"
  date "+%H:%M:%S keys done"
  osascript -e 'quit app "TextEdit"' >/dev/null 2>&1 || pkill -x TextEdit; sleep 2
  printf 'typed text, code points: '; python3 -c 'import sys; print(" ".join("U+%04X" % ord(c) for c in open(sys.argv[1], encoding="utf-8").read()))' "$2"
}

echo "== control: U.S. layout"
run com.apple.keylayout.US /tmp/typing-control.txt
if [ "$(cat /tmp/typing-control.txt)" = "asdf" ]; then echo "control: PASS"; else echo "control: FAIL (this machine did not take the test's key presses; the result below says nothing)"; fail=2; fi

echo "== Rohingya Phonetic"
# GitHub's test Macs cannot answer Apple's "Allow ... to enable ...?" question, so there (and only there) the
# keyboard is entered in the list of enabled keyboards directly. On a person's Mac this is never done.
if [ "${GITHUB_ACTIONS:-}" = "true" ]; then
  B=com.shofialom.inputmethod.RLIRohingyaPhonetic
  defaults write com.apple.HIToolbox AppleEnabledInputSources -array-add "<dict><key>Bundle ID</key><string>$B</string><key>InputSourceKind</key><string>Keyboard Input Method</string></dict>"
  defaults write com.apple.HIToolbox AppleEnabledInputSources -array-add "<dict><key>Bundle ID</key><string>$B</string><key>Input Mode</key><string>$MODE</string><key>InputSourceKind</key><string>Input Mode</string></dict>"
  defaults write com.apple.inputsources AppleEnabledThirdPartyInputSources -array-add "<dict><key>Bundle ID</key><string>$B</string><key>InputSourceKind</key><string>Keyboard Input Method</string></dict>"
  defaults write com.apple.inputsources AppleEnabledThirdPartyInputSources -array-add "<dict><key>Bundle ID</key><string>$B</string><key>Input Mode</key><string>$MODE</string><key>InputSourceKind</key><string>Input Mode</string></dict>"
  killall cfprefsd TextInputMenuAgent TextInputSwitcher 2>/dev/null; sleep 5
  defaults read com.apple.HIToolbox AppleEnabledInputSources | grep -c RLIRohingyaPhonetic
fi
run "$MODE" /tmp/typing-rohingya.txt
python3 - /tmp/typing-rohingya.txt <<'P' || fail=1
import sys
text = open(sys.argv[1], encoding="utf-8").read()
rohingya = [c for c in text if 0x10D00 <= ord(c) <= 0x10D3F]
latin = [c for c in text if c.isascii() and c.isalpha()]
ok = len(rohingya) >= 4 and not latin
print("typing: %s (%d Rohingya letters, %d English letters)" % ("PASS" if ok else "FAIL", len(rohingya), len(latin)))
sys.exit(0 if ok else 1)
P

echo "== keyboard program"
pgrep -fl RLIRohingyaPhonetic || echo "keyboard program is not running"
echo "== what macOS logged about the keyboard's connection"
log show --start "$START" --style compact --predicate 'process == "imklaunchagent" OR eventMessage CONTAINS "InputMethodConnectionName" OR eventMessage CONTAINS "RLIRohingyaPhonetic"' 2>/dev/null | grep -v "^Filtering" | grep -v "xpc:connection\|log run noninteractively\|networkextension\|appinstallation" | grep -i -E "Refusing|Endpoint|LaunchInputMethod|Overriding|RLIRohingyaPhonetic" | cut -c1-300 | tail -40
echo "== input method messages of macOS while the keyboard was selected"
log show --start "$START" --style compact --predicate 'process == "imklaunchagent" OR process == "TextInputMenuAgent" OR process == "TextEdit" OR process == "launchservicesd"' 2>/dev/null | grep -v "^Filtering" | grep -v "xpc:connection" | grep -i -E "imk|inputmethod|input method|TSM|RLIRohingya|LaunchInput" | cut -c1-260 | tail -45
if log show --start "$START" --style compact --predicate 'process == "imklaunchagent"' 2>/dev/null | grep -v "^Filtering" | grep -q "Refusing connection name"; then
  echo "connection name: FAIL (macOS refused it)"; fail=1
else
  echo "connection name: not refused"
fi
/tmp/type-keys com.apple.keylayout.US >/dev/null 2>&1 || true
exit $fail
