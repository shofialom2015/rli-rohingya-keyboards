#!/bin/bash
# Headless end-to-end test: real IBus daemon + our engine + a GTK text box, keys sent with xdotool.
set -u
export LC_ALL=C.UTF-8
D=$(cd "$(dirname "$0")/.." && pwd); OUT=/tmp/rli-out.txt; rm -f "$OUT"
mkdir -p /tmp/rlicomp
printf '#!/bin/sh\nexec %s "$@" 2>>/tmp/engine.log\n' "${ENGINE:-$D/rli-engine}" > /tmp/rlicomp/engine.sh; chmod +x /tmp/rlicomp/engine.sh
sed "s#/usr/lib/rli-keyboard/rli-engine#/tmp/rlicomp/engine.sh#" "$D/rli-keyboard.xml" > /tmp/rlicomp/rli-keyboard.xml
Xvfb :99 -screen 0 1024x768x24 >/dev/null 2>&1 & XP=$!; export DISPLAY=:99; sleep 1
export IBUS_COMPONENT_PATH=/tmp/rlicomp:/usr/share/ibus/component GTK_IM_MODULE=ibus
ibus-daemon -r -n test --panel=disable --emoji-extension=disable >/tmp/ibusd.log 2>&1 & sleep 2
ibus engine rli-rohingya; echo "engine: $(ibus engine)"
"${PY:-python3}" "$D/test/app.py" "$OUT" & AP=$!; sleep 2
X=xdotool; $X windowfocus --sync "$($X search --onlyvisible --name RLITEST | head -1)"; $X key --delay 80 x; sleep 0.5; echo "after x: $(cat $OUT)"
$X key --delay 80 a b space        # vowel A, Ba + space -> Sakin added after Ba (automatic Sakin)
$X key --delay 80 shift+s m shift+s b shift+s shift+s space   # Sakin key: types wherever pressed: after space, after Ma, after Ba, twice
$X key --delay 80 k a shift+f      # Ka, vowel A, Tela (Shift+F)
$X key --delay 80 space shift+u    # space; Shift+U types nothing
$X keydown ISO_Level3_Shift key 1 keyup ISO_Level3_Shift   # AltGr+1 -> English 1
$X keydown ISO_Level3_Shift key shift+bracketleft keyup ISO_Level3_Shift   # AltGr+Shift+[ -> {
$X key --delay 80 bracketleft      # [ key types ] (mirrored)
$X key --delay 80 3 period a s Return   # Rohingya 3, full stop, vowel A, Sa, Enter -> Sakin added before Enter
$X key --delay 80 KP_7               # number pad 7 (Num Lock on) -> Rohingya 7
WANT=$(printf '\U00010D10\U00010D1D\U00010D01\U00010D22 \U00010D22\U00010D14\U00010D22\U00010D01\U00010D22\U00010D22 \U00010D11\U00010D1D\U00010D25 1{]\U00010D33\u06D4\U00010D1D\U00010D0F\U00010D22\U00010D37')
WORDS="$D/../../engine-rust/rsk-core/data/words.txt"
if [ -s "$WORDS" ]; then   # word suggestions (only when the word list is built in; the public source has none)
  $X key --delay 120 space k Up Right Return   # K, Up arrow into the row, Right to the 2nd word, Enter picks it
  $X key --delay 120 x o f Up Return   # the founder's full name: three letters, Up arrow, Enter picks the first offer
  FULL=$(grep -m1 ' ' "$WORDS")   # the one two-word entry of the shared list
  SUG2=$(python3 -c "import ctypes;L=ctypes.CDLL('$D/../target/release/librsk_desktop.so');L.rsk_suggest.restype=ctypes.c_void_p;print(ctypes.string_at(L.rsk_suggest('\U00010D37 \U00010D11'.encode(),3,0)).decode().split(chr(1))[1])")
  WANT="$WANT $SUG2 $FULL "
fi
sleep 1
GOT=$(cat $OUT)
python3 -c "import sys;t=sys.argv[1];print(' '.join('U+%04X'%ord(c) for c in t))" "$GOT"
if [ "$GOT" = "$WANT" ]; then echo "IBUS END-TO-END: PASS"; else echo "IBUS END-TO-END: FAIL"; python3 -c "import sys;t=sys.argv[1];print('want',' '.join('U+%04X'%ord(c) for c in t))" "$WANT"; fi
kill $AP; ibus exit 2>/dev/null; kill $XP
