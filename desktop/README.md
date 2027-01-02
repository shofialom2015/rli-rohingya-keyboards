# Rohingya Phonetic Keyboard for computers

Version 2.0.21 for Windows, 2.0.9 for macOS and Linux.

Designed, developed, and built by **Shofi Alom**\
Founder of the Rohingya Language Institute | Senior Electrical Engineering Student, Western Michigan University | Software Developer | Rohingya Linguist and Advocate\
Published by Shofi Alom\
[www.shofialom.com](https://www.shofialom.com) · [www.rohingyalanguageinstitute.org](https://www.rohingyalanguageinstitute.org)

Every edition is generated from one file, `layout/layoutD.json` (layout of 29 December 2026: Sakin moved from Shift+Q
to Shift+S and Tela from Shift+E to Shift+F). `layout/layout.py` checks its SHA-256 fingerprint before anything is
generated, so a build can never drift from the published layout. The full key reference is in [`docs/layout.md`](../docs/layout.md).

## Behaviour (same on every system)

| Feature | Behaviour |
| --- | --- |
| Letters | Each letter is on the US QWERTY key with the same or the closest sound (B Ba, K Ka, M Ma, V vowel carrier A). |
| Shift | The second letter or mark of a key: W Kinna Wa, R Rda, T Ta, Y Kinna Ya, A Taana, S Sakin, D Da, F Tela, G Nga, H Har Bhai, K Kha, V Thossi, N Nakhon Na. A key with no second character types nothing with Shift. |
| Digits | The number row and the number pad type Rohingya digits 𐴰 to 𐴹. Shift with the number pad keeps Home, End and the arrows. |
| Punctuation | `,` types ، · `.` types ۔ · `;` types ؛ · Shift+`/` types ؟ · `/` stays `/`. |
| Brackets | Mirrored, as in Urdu, so they display correctly in right-to-left text. |
| AltGr / Option | Types the ordinary US English character of the key, with or without Shift. The grave key types English only. |
| Automatic Sakin | Added at the end of a word that has a vowel sign (space, Enter or punctuation) after the 15 letters that take Sakin: Ba, Pa, Tha, Ta, Ha, Kha, Fa, Dha, Sa, Sha, Ga, La, Wa, Kinna Wa and Kinna Ya. Never after the other 13 letters, and never when a tone mark is on the letter. |
| Sakin key | Shift+S types a Sakin wherever it is pressed, like every other mark. |
| Marks | Any other mark may follow any letter, in any order. |
| Hidden characters | None. No direction marks, Tatweel, ZWJ or ZWNJ are ever added. |
| Two hyphens | `--` becomes a long dash (—). |
| Word suggestions | From the word list by Shofi Alom, in collaboration with the Rohingya National Education Board (RNEB), when it is built in (not included in this repository). |
| Privacy | No network code. Nothing typed is stored or sent. |

## Editions

| System | Edition | Source | Automatic Sakin |
| --- | --- | --- | --- |
| Windows 10 and 11 | Text Services Framework keyboard for 64-bit and 32-bit programs, also on Windows on Arm, Settings app, installer | `windows/` | Yes |
| Windows | Layout source for Microsoft Keyboard Layout Creator | `windows/klc/RLIRohg.klc` | No |
| macOS 11 or later | Input method (InputMethodKit, Apple silicon and Intel) and installer package | `mac/` | Yes |
| macOS | Keyboard layout bundle, no program needed | `mac/keylayout/` | Yes (space and punctuation) |
| Linux | IBus engine (C and the Rust engine) in a Debian package | `linux/` | Yes |
| Linux | m17n input method (ibus-m17n, fcitx5-m17n) | `linux/m17n/` | Yes (space and punctuation) |
| Linux | XKB layout `rhg` (X11 and Wayland) | `linux/xkb/` | No |
| Linux | GNOME on-screen keyboard | `linux/gnome-osk/` | Not applicable |

All editions install the RLI Sans font, based on Google's Noto Sans Hanifi Rohingya (SIL Open Font License, see
[`fonts/SOURCE.md`](fonts/SOURCE.md)).

## Building

On Linux (Ubuntu 24.04 tested):

```sh
cd desktop
python3 layout/layout.py        # checks layoutD.json and writes layout.json
python3 layout/gen.py           # engine key table (rsk-desktop/src/keymap.rs)
python3 layout/gen_layouts.py   # .klc, macOS .keylayout, XKB, m17n
python3 layout/gen_docs.py      # docs/layout.md
cargo test -p rsk-desktop
cargo build --release -p rsk-desktop
bash windows/build.sh           # Windows keyboard and installer (needs mingw-w64 and nsis;
                                # for Windows on Arm see the top of windows/build-arm64.sh)
bash linux/build-engine.sh      # Linux IBus engine (needs libibus-1.0-dev)
bash linux/build-deb.sh         # Debian package
```

On a Mac: `bash mac/build-mac.sh` builds the input method and the `.pkg` (needs the Xcode command line tools;
signing and notarisation settings are described at the top of the script).

Windows code signing: see [`windows/sign/README-SIGNING.md`](windows/sign/README-SIGNING.md).

## Testing

```sh
gcc tests/m17ntest.c -o tests/m17ntest $(pkg-config --cflags --libs m17n-shell)   # needs libm17n-dev
python3 tests/verify_all.py
```

`verify_all.py` checks every key of every edition against `layout/layoutD.json`: the engine with Linux, macOS and
Windows key codes, the Windows `.klc`, the macOS `.keylayout` (including its built-in Sakin), the XKB layout typed
with libxkbcommon, the m17n method typed with libm17n, the GNOME on-screen keyboard, the Sakin rule for every letter,
and 1,500 random typing runs comparing m17n with the engine. Result with the layout of
29 December 2026: 5,127 checks, 0 failed.

`PEN_SECONDS=600 python3 tests/verify_all.py` adds a timed random test that also checks that no hidden or forbidden
character is ever produced.

On real systems: `linux/test/run.sh` types through a real IBus session; `windows/test/vktest.c` and
`windows/test/tsftest.cpp` test the Windows keyboard on a Windows PC, and `.github/workflows/windows-tests.yml` types
in Word, Excel, PowerPoint, LibreOffice, a browser and the search boxes of Windows on GitHub's machines (see
[`windows/tests/README-TESTS.md`](windows/tests/README-TESTS.md)); `mac/test/keylayout-test.swift` tests the
macOS layout bundle.

## Installing

The macOS and Linux versions still show the earlier name, RLI Rohingya Phonetic, in the keyboard list.

- **Windows**: run the installer. It adds the Rohingya language with Rohingya Phonetic Keyboard and installs the font.
  Switch keyboards with Windows key + Space. Remove it in Settings > Apps. Silent install: `/S`.
- **macOS**: install the `.pkg`, or copy the layout bundle to `~/Library/Keyboard Layouts`, then add it in System
  Settings > Keyboard > Text Input.
- **Linux**: `sudo apt install ./rli-rohingya-phonetic_2.0.9_amd64.deb`, sign out and in, then Settings > Keyboard >
  Input Sources > Rohingya > RLI Rohingya Phonetic.
