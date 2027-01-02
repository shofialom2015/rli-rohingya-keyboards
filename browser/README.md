# Rohingya Phonetic Keyboard: browser, Chromebook and Keyman editions

Version 1.3.5 · Keyman keyboard 1.4

The Rohingya Phonetic layout for web browsers, Chromebooks and the free Keyman app. These editions still have layout
1.0: Sakin is on Shift+Q and Tela on Shift+E. The Windows, macOS and Linux keyboards have them on Shift+S and Shift+F.

| Folder | What it is |
|---|---|
| `web-extension/src/` | Browser extension for Chrome, Edge, Brave, Opera, Vivaldi, Firefox and Safari |
| `chromeos-ime/` | System keyboard for Chromebooks (Settings > Keyboard and inputs) |
| `safari/` | One command that turns the Safari package into an Xcode project (Mac, iPhone and iPad) |
| `keyman/rli_rohingya_phonetic/` | Keyman keyboard source: rules, on-screen keyboard, phone and tablet layout, package |
| `shared/` | Typing engine, layout data, word suggestions and the RLI Keyboard Hub client, shared by the editions above |
| `tools/` | Generators and the package builder |
| `tests/` | Automated tests (see `tests/README.md`) |
| `fonts/`, `icons/` | RLI Sans font (SIL Open Font License 1.1) and the icons |

## How it types

- Letters sit on the US keys that sound the same; Rohingya digits on the number row and number pad.
- Shift on a key with no second letter types nothing. The ` key types nothing in Rohingya.
- Brackets are mirrored, as on Urdu keyboards, so they look right in right-to-left text.
- AltGr (right Alt), or Option on a Mac, types English (US).
- Sakin is added automatically at the end of a word after the 15 letters that take it. Never in password, number
  or phone-number boxes.
- No mark restrictions: the Sakin key types a Sakin wherever it is pressed.
- No hidden direction marks: the keyboard types only the letters pressed.
- Ctrl, Cmd and left-Alt shortcuts stay with the system.
- Word suggestions with the same rules as the phone keyboards, and the answer for a sum such as 4+5=.

## Build

```
python3 tools/gen.py      # reads tools/layoutD-1.0.json (fingerprint checked), writes shared/*.js
python3 tools/build.py    # writes every browser and Chromebook package to dist/
python3 tools/keyman.py   # writes the Keyman keyboard source
cd keyman/rli_rohingya_phonetic && npx @keymanapp/kmc build .
```

The word list is not part of the public source. Without `shared/words.txt` the keyboards type exactly the same but
offer no word suggestions. Word list: Shofi Alom, in collaboration with the Rohingya National Education Board (RNEB).

## Privacy

Typing happens on the device: nothing typed is stored, logged or sent. The browser and Chromebook editions contain a
client for the RLI Keyboard Hub (`shared/rli-hub.js`) for signed word-list updates and anonymous usage counts; it sends
nothing at all while `shared/hub-keys.txt` holds no key, as in this source. The Keyman edition has no network code.

## Credit and licence

Designed, developed, and built by **Shofi Alom**\
Founder of the Rohingya Language Institute | Senior Electrical Engineering Student, Western Michigan University | Software Developer | Rohingya Linguist and Advocate\
Published by Shofi Alom\
[www.shofialom.com](https://www.shofialom.com) · [www.rohingyalanguageinstitute.org](https://www.rohingyalanguageinstitute.org)

© 2026 Shofi Alom, Founder of the Rohingya Language Institute. Code under the MIT License (`LICENSE.txt`); the RLI Sans
font under the SIL Open Font License 1.1 (`fonts/OFL.txt`).
