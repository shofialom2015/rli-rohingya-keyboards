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

run() {   # run <input source id> <file> [key codes]
  local source=$1 file=$2; shift 2
  : > "$file"
  while pgrep -x TextEdit >/dev/null; do sleep 1; done; sleep 4
  open -a TextEdit "$file"; sleep 6
  for n in $(seq 1 10); do   # the empty document must be open before keys are pressed
    [ "$(osascript -e 'tell application "TextEdit" to count documents' 2>/dev/null)" = 1 ] && break
    open -a TextEdit "$file"; sleep 3
  done
  echo "open documents: $(osascript -e 'tell application "TextEdit" to count documents' 2>&1)"
  date "+%H:%M:%S keys start"
  /tmp/type-keys "$source" "$@"; echo "type-keys exit: $?"
  date "+%H:%M:%S keys done"
  printf 'text in the window: '; osascript -e 'tell application "TextEdit" to get text of front document' 2>&1 |
    python3 -c 'import sys; print(" ".join("U+%04X" % ord(c) for c in sys.stdin.read().rstrip("\n")))'
  osascript -e 'quit app "TextEdit"' >/dev/null 2>&1 || pkill -x TextEdit; sleep 2
  printf 'typed text, code points: '; python3 -c 'import sys; print(" ".join("U+%04X" % ord(c) for c in open(sys.argv[1], encoding="utf-8").read()))' "$file"
}

echo "== control: U.S. layout"
run com.apple.keylayout.US /tmp/typing-control.txt
if [ "$(cat /tmp/typing-control.txt)" = "asdf" ]; then echo "control: PASS"; else echo "control: FAIL (this machine did not take the test's key presses; the result below says nothing)"; fail=2; fi

# The plain layout, selected like Urdu or Arabic: S A D space (a word with a vowel sign ending in Dha: Sakin is added),
# then S D space (no vowel sign: no Sakin), in a real app.
echo "== plain layout: automatic Sakin in a real app"
run layout:org.rohingyalanguageinstitute.keyboardlayout.rli-rohingya-phonetic /tmp/typing-layout.txt 1 0 2 49 1 2 49
python3 - /tmp/typing-layout.txt <<'P' || fail=1
import sys
text = open(sys.argv[1], encoding="utf-8").read()
want = "\U00010D0F\U00010D1D\U00010D0A\U00010D22 \U00010D0F\U00010D0A "
print("plain layout typing: %s" % ("PASS" if text == want else "FAIL, expected " + " ".join("U+%04X" % ord(c) for c in want)))
sys.exit(0 if text == want else 1)
P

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
for round in 1 2 3; do
  echo "-- round $round: the keyboard program is not running, U.S. is selected first"
  /tmp/type-keys com.apple.keylayout.US --select-only
  pkill -x RLIRohingyaPhonetic 2>/dev/null; sleep 2
  run "$MODE" /tmp/typing-rohingya-$round.txt
  python3 - /tmp/typing-rohingya-$round.txt <<'P' || fail=1
import sys
text = open(sys.argv[1], encoding="utf-8").read()
rohingya = [c for c in text if 0x10D00 <= ord(c) <= 0x10D3F]
latin = [c for c in text if c.isascii() and c.isalpha()]
ok = len(rohingya) >= 4 and not latin
print("typing: %s (%d Rohingya letters, %d English letters)" % ("PASS" if ok else "FAIL", len(rohingya), len(latin)))
sys.exit(0 if ok else 1)
P
done

echo "== keyboard program"
pgrep -fl RLIRohingyaPhonetic || echo "keyboard program is not running"
echo "== what macOS logged about the keyboard's connection"
log show --start "$START" --style compact --predicate 'process == "imklaunchagent" OR eventMessage CONTAINS "InputMethodConnectionName" OR eventMessage CONTAINS "RLIRohingyaPhonetic"' 2>/dev/null | grep -v "^Filtering" | grep -v "xpc:connection\|log run noninteractively\|networkextension\|appinstallation" | grep -i -E "Refusing|Endpoint|LaunchInputMethod|Overriding|RLIRohingyaPhonetic" | cut -c1-300 | tail -40
echo "== input method messages of macOS while the keyboard was selected"
log show --start "$START" --style compact --predicate 'process == "imklaunchagent" OR process == "TextInputMenuAgent" OR process == "TextEdit" OR process == "launchservicesd"' 2>/dev/null | grep -v "^Filtering" | grep -v "xpc:connection\|CapsLockLED" | grep -i -E "imk|inputmethod|input method|TSM|RLIRohingya|LaunchInput" | cut -c1-260 | tail -45
if log show --start "$START" --style compact --predicate 'process == "imklaunchagent"' 2>/dev/null | grep -v "^Filtering" | grep -q "Refusing connection name"; then
  echo "connection name: FAIL (macOS refused it)"; fail=1
else
  echo "connection name: not refused"
fi
/tmp/type-keys com.apple.keylayout.US --select-only >/dev/null 2>&1 || true
exit $fail
