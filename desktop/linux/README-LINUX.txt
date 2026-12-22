RLI Rohingya Phonetic Keyboard for Linux
Rohingya Keyboard by RLI
Designed, developed, and built by Shofi Alom
Founder of the Rohingya Language Institute | Senior Electrical Engineering Student, Western Michigan University | Software Developer | Rohingya Linguist and Advocate
Published by Shofi Alom
www.shofialom.com · www.rohingyalanguageinstitute.org
Word list: Shofi Alom, in collaboration with the Rohingya National Education Board (RNEB)
© 2026 Shofi Alom, Founder of the Rohingya Language Institute

Install:  sudo apt install ./rli-rohingya-phonetic_2.0.9_amd64.deb
That is all: "RLI Rohingya Phonetic" is added to your input sources by itself (at once if
you are signed in, otherwise at your next login; once only, so if you remove it, it stays
removed). Switch keyboards with Super+Space, or with the language menu at the top right.
Word suggestions appear under the word you type, like on the phone. Most apps start a line
from the right when it begins with a Rohingya letter, and from the left for English.

The package gives you three ways to type, all with the same layout:
 1. IBus engine "RLI Rohingya Phonetic" (recommended): automatic Sakin on space,
    punctuation and Enter, exactly like the phone app. It is one small native
    program (C for IBus + the same Rust typing engine as the phone app).
 2. m17n method "rhg-rli-phonetic" (for ibus-m17n and fcitx5-m17n): automatic
    Sakin on space and punctuation.
 3. XKB layout "rhg" (no input method needed, no automatic Sakin): run
    sudo /usr/share/rli-keyboard/install-xkb.sh  to list it in Settings, or try  setxkbmap rhg

Letters sit on their sound keys (B = Ba, K = Ka ...). Shift gives the second letter
or mark of a key; a key with no second character types nothing with Shift.
The number row and number pad type Rohingya digits. Right Alt (AltGr) types English.
Nothing typed is stored or sent; the keyboard has no network code.
