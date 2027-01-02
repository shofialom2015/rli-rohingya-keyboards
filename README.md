# Rohingya Phonetic Keyboard

[![CI](https://github.com/shofialom2015/rohingya-phonetic-keyboard/actions/workflows/ci.yml/badge.svg)](https://github.com/shofialom2015/rohingya-phonetic-keyboard/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

**A free, open-source keyboard for the Rohingya Script on every device: Windows, macOS and Linux computers, Android
phones and tablets, iPhone and iPad, Chromebooks and web browsers, with the standard layout published by Shofi
Alom.**

Designed, developed, and built by **Shofi Alom**\
Founder of the Rohingya Language Institute | Senior Electrical Engineering Student, Western Michigan University | Software Developer | Rohingya Linguist and Advocate\
Published by Shofi Alom\
[www.shofialom.com](https://www.shofialom.com) · [www.rohingyalanguageinstitute.org](https://www.rohingyalanguageinstitute.org)

---

## Contents

- [About the script](#about-the-script)
- [About the keyboard](#about-the-keyboard)
- [Supported systems](#supported-systems)
- [Install](#install)
- [Build from source](#build-from-source)
- [Repository layout](#repository-layout)
- [Word list](#word-list)
- [Privacy and security](#privacy-and-security)
- [Contributing](#contributing)
- [Licence and credit](#licence-and-credit)

## About the script

The Rohingya Script, also known as **Hanifi Rohingya**, is the alphabet of the Rohingya language. It is written
from right to left and is encoded in Unicode in the block **Hanifi Rohingya, U+10D00 to U+10D3F**.

## About the keyboard

Rohingya Phonetic Keyboard is a **QWERTY-based phonetic keyboard**: every Rohingya letter sits on the English (US QWERTY)
key with the same or the closest sound, so anyone who can type English can type Rohingya at once.

| Key | Types | | Key | Types |
| --- | --- | --- | --- | --- |
| B | 𐴁 Ba | | K | 𐴑 Ka |
| M | 𐴔 Ma | | S | 𐴏 Sa |
| N | 𐴕 Na | | L | 𐴓 La |

- **Shift** gives the second letter or mark of a key (Thossi, Tela, Har Bhai, Taana, Sakin, Nakhon Na, Kinna Wa,
  Kinna Ya and more).
- **Sakin** is added automatically at the end of a word that has a vowel sign, following the Sakin rule of the
  standard layout.
- The number row and the number pad type **Rohingya digits** (𐴰 to 𐴹).
- **Right Alt** (AltGr, or Option on a Mac) types English, so a quick English word never needs a keyboard switch.
- **No hidden characters**: no direction marks, Tatweel, ZWJ or ZWNJ are ever added.
- **The same letter keys on every device**: Windows, macOS, Linux, Android, iPhone and iPad, Chromebooks and web
  browsers. On computers Sakin is on Shift+S and Tela on Shift+F since 29 December 2026; the other editions follow.

The complete key reference is in [`docs/layout.md`](docs/layout.md).

The keyboard was published until December 2026 as "RLI Rohingya Phonetic Keyboard". Versions released under that name
still show "RLI Rohingya Phonetic" in the keyboard list; the Windows source has the new name, and the other editions
follow in a coming version.

## Supported systems

Rohingya Phonetic Keyboard is one keyboard for every device. Each edition uses the same letter keys and the same typing
rules.

| System | Edition | Source in this repository |
| --- | --- | --- |
| Windows 10 and 11 | Text Services Framework keyboard for 64-bit and 32-bit programs, also on Arm, Settings app and installer | Yes |
| macOS 11 or later | Input method (Apple silicon and Intel) and a keyboard layout bundle | Yes |
| Linux | IBus engine (Debian package), m17n input method, XKB layout and GNOME on-screen keyboard | Yes |
| Android 7.0 or later | Keyboard app for phones and tablets | Yes |
| iPhone and iPad (iOS 15 or later) | Keyboard app | Yes |
| Chromebooks (ChromeOS) | System input method | Yes |
| Chrome, Edge, Brave, Opera, Vivaldi, Firefox and Safari | Browser extension | Yes |
| Keyman (Windows, macOS, Linux, Android, iOS, web) | Keyman keyboard package | Yes |

Every computer edition is generated from one layout file and checked key by key against it. Details:
[`desktop/README.md`](desktop/README.md), [`android/README.md`](android/README.md),
[`ios/README.md`](ios/README.md) and [`browser/README.md`](browser/README.md).

## Install

Signed installers for Windows, macOS and Linux will be published on the
[Releases](https://github.com/shofialom2015/rohingya-phonetic-keyboard/releases) page. Until then, build from source as
described below. Step-by-step installation for each system is in
[`desktop/README.md`](desktop/README.md#installing).

## Build from source

Requirements on Linux (Ubuntu 24.04 tested): Rust (stable), Python 3, `gcc`, `pkg-config`; for the Linux engine
`libibus-1.0-dev`; for the Windows edition `mingw-w64` and `nsis`. The macOS edition is built on a Mac with the Xcode
command line tools.

```sh
# Typing engine
(cd engine-rust/rsk-core && cargo test)

# Desktop library and every layout file
cd desktop
cargo test -p rsk-desktop && cargo build --release -p rsk-desktop
python3 tests/verify_all.py          # checks every key of every edition

# Packages
bash linux/build-engine.sh && bash linux/build-deb.sh    # Linux
bash windows/build.sh                                    # Windows (cross-compiled)
bash mac/build-mac.sh                                    # macOS (on a Mac)
```

Phones, tablets, Chromebooks and browsers: see [`android/README.md`](android/README.md),
[`ios/README.md`](ios/README.md) and [`browser/README.md`](browser/README.md).

## Repository layout

| Folder | Contents |
| --- | --- |
| `engine-rust/rsk-core` | The typing engine (Rust): spelling rules, automatic Sakin, word suggestions. No network, no storage, no unsafe code. |
| `engine-rust/rsk-android` | The engine for the Android app (JNI library `librsk.so`). |
| `engine-rust/rsk-ffi` | The engine for the iPhone and iPad app (C interface, `include/rsk.h`). |
| `desktop/layout` | The layout (`layoutD.json`) and the generators for every system's layout file. |
| `desktop/rsk-desktop` | The engine as a library with a C interface for the Windows, macOS and Linux keyboards. |
| `desktop/windows` | Windows keyboard (Text Services Framework, C++), Settings app, installer and signing scripts. |
| `desktop/mac` | macOS input method (Swift), keyboard layout bundle and installer. |
| `desktop/linux` | Linux IBus engine (C), m17n and XKB files, GNOME on-screen keyboard, Debian package. |
| `desktop/fonts` | The RLI Sans font, with its licence (SIL Open Font License 1.1). |
| `desktop/tests` | Checks every key of every edition against the layout. |
| `android` | Android keyboard app (Java). |
| `ios` | iPhone and iPad keyboard app (Swift). |
| `browser` | Browser extension, Chromebook input method and Keyman keyboard (JavaScript). |
| `docs` | Key reference, privacy policy and project website pages. |

## Word list

The suggestion word list was compiled by Shofi Alom in collaboration with the Rohingya National Education Board
(RNEB), of which he has been a senior member for seven years. The word list is not included in this repository.
Builds from this source type exactly the same but offer no word suggestions
([details](engine-rust/rsk-core/data/README.md)). The published installers and apps include the word list.

## Privacy and security

Nothing you type is ever stored or sent anywhere: every edition turns keys into Rohingya Script on the device.

| Edition | Network use |
| --- | --- |
| Windows, macOS, Linux, Keyman | None. These editions contain no network code. |
| Android and iPhone apps | Anonymous usage statistics over HTTPS (app version, system version, device model, language and country settings; never typed text or any identifier). On iPhone and iPad the keyboard has no network access and only the app sends them. |
| Browser extension and Chromebook | A client for signed word-list updates and anonymous usage counts. It sends nothing while no hub key is built in, as in this source. |

See the [privacy policy](docs/privacy.md) and the [security policy](SECURITY.md), which explains how to report a
vulnerability privately.

## Contributing

Issues and pull requests are welcome. Please read [`CONTRIBUTING.md`](CONTRIBUTING.md) first: the key layout itself
is a published standard and changes only through its publisher, Shofi Alom. Changes are listed in
[`CHANGELOG.md`](CHANGELOG.md).

## Licence and credit

Free and open source under the **MIT License** ([`LICENSE`](LICENSE)). Anyone may use, change and share the code;
every copy must keep the copyright notice crediting **Shofi Alom**.

Credits:

- Word list: Shofi Alom, in collaboration with the Rohingya National Education Board (RNEB)
- Typeface: RLI Sans, published by Shofi Alom, based on Google's Noto Sans Hanifi Rohingya; licensed under the SIL
  Open Font License, Version 1.1 ([`desktop/fonts/OFL.txt`](desktop/fonts/OFL.txt))

The names "Rohingya Phonetic Keyboard", "RLI Rohingya Phonetic Keyboard" (its earlier name), "RLI" and "Rohingya
Language Institute" identify the keyboards published by Shofi Alom and are not granted by the licence.

---

© 2026 Shofi Alom, Founder of the Rohingya Language Institute.
