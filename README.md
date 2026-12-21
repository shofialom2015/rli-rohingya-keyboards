# RLI Rohingya Phonetic

[![CI](https://github.com/shofialom2015/rli-rohingya-keyboards/actions/workflows/ci.yml/badge.svg)](https://github.com/shofialom2015/rli-rohingya-keyboards/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

**A free, open-source keyboard for the Rohingya Script on every device: Windows, macOS and Linux computers, Android
phones and tablets, iPhone and iPad, Chromebooks and web browsers, with the standard layout published by the
Rohingya Language Institute (RLI).**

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

RLI Rohingya Phonetic is a **QWERTY-based phonetic keyboard**: every Rohingya letter sits on the English (US QWERTY)
key with the same or the closest sound, so anyone who can type English can type Rohingya at once.

| Key | Types | | Key | Types |
| --- | --- | --- | --- | --- |
| B | 𐴁 Ba | | K | 𐴑 Ka |
| M | 𐴔 Ma | | S | 𐴏 Sa |
| N | 𐴕 Na | | L | 𐴓 La |

- **Shift** gives the second letter or mark of a key (Thossi, Tela, Har Bhai, Taana, Sakin, Nakhon Na, Kinna Wa,
  Kinna Ya and more).
- **Sakin** is added automatically at the end of a word, following the Institute's Sakin rule.
- The number row and the number pad type **Rohingya digits** (𐴰 to 𐴹).
- **Right Alt** (AltGr, or Option on a Mac) types English, so a quick English word never needs a keyboard switch.
- **No hidden characters**: no direction marks, Tatweel, ZWJ or ZWNJ are ever added.
- **One layout on every device**: Windows, macOS, Linux, Android, iPhone and iPad, Chromebooks and web browsers.

The complete key reference is in [`docs/layout.md`](docs/layout.md).

## Supported systems

RLI Rohingya Phonetic is one keyboard for every device. Each edition uses the same layout and the same typing
engine.

| System | Edition | Source in this repository |
| --- | --- | --- |
| Windows 10 and 11 | Text Services Framework keyboard for 64-bit and 32-bit programs, Settings app and installer | Yes |
| macOS 11 or later | Input method (Apple silicon and Intel) and a keyboard layout bundle | Yes |
| Linux | IBus engine (Debian package), m17n input method, XKB layout and GNOME on-screen keyboard | Yes |
| Android phones and tablets | Keyboard app | Planned |
| iPhone and iPad | Keyboard app | Planned |
| Chromebooks (ChromeOS) | Keyboard extension | Planned |
| Web browsers | Browser extension | Planned |

Every computer edition is generated from one layout file and checked key by key against it. Details:
[`desktop/README.md`](desktop/README.md).

## Install

Signed installers for Windows, macOS and Linux will be published on the
[Releases](https://github.com/shofialom2015/rli-rohingya-keyboards/releases) page. Until then, build from source as
described below. Step-by-step installation for each system is in
[`desktop/README.md`](desktop/README.md#installing).

## Build from source

Requirements on Linux (Ubuntu 24.04 tested): Rust (stable), Python 3, `gcc`, `pkg-config`; for the Linux engine
`libibus-1.0-dev`; for the Windows edition `mingw-w64` and `nsis`. The macOS edition is built on a Mac with the Xcode
command line tools.

```sh
# Typing engine
cd engine-rust/rsk-core && cargo test

# Desktop library and every layout file
cd ../../desktop
cargo test -p rsk-desktop && cargo build --release -p rsk-desktop
python3 tests/verify_all.py          # checks every key of every edition

# Packages
bash linux/build-engine.sh && bash linux/build-deb.sh    # Linux
bash windows/build.sh                                    # Windows (cross-compiled)
bash mac/build-mac.sh                                    # macOS (on a Mac)
```

## Repository layout

| Folder | Contents |
| --- | --- |
| `engine-rust/rsk-core` | The typing engine (Rust): spelling rules, automatic Sakin, word suggestions. No network, no storage, no unsafe code. |
| `desktop/layout` | The layout (`layoutD.json`) and the generators for every system's layout file. |
| `desktop/rsk-desktop` | The engine as a library with a C interface for the Windows, macOS and Linux keyboards. |
| `desktop/windows` | Windows keyboard (Text Services Framework, C++), Settings app, installer and signing scripts. |
| `desktop/mac` | macOS input method (Swift), keyboard layout bundle and installer. |
| `desktop/linux` | Linux IBus engine (C), m17n and XKB files, GNOME on-screen keyboard, Debian package. |
| `desktop/fonts` | Google's Noto Sans Hanifi Rohingya, unchanged, with its licence. |
| `desktop/tests` | Checks every key of every edition against the layout. |
| `docs` | Key reference, privacy policy and project website pages. |

The Android, iPhone and iPad, Chromebook and browser editions will be added to this repository under the same
licence and the same author credit, with the same layout and the same typing engine.

## Word list

The suggestion word list was compiled by Shofi Alom in collaboration with the Rohingya National Education Board
(RNEB), of which he has been a senior member for seven years. The word list is not included in this repository.
Builds from this source type exactly the same but offer no word suggestions
([details](engine-rust/rsk-core/data/README.md)). The RLI installers include the word list.

## Privacy and security

The keyboard has no network code. Nothing you type is stored or sent anywhere. See the
[privacy policy](docs/privacy.md) and the [security policy](SECURITY.md), which explains how to report a
vulnerability privately.

## Contributing

Issues and pull requests are welcome. Please read [`CONTRIBUTING.md`](CONTRIBUTING.md) first: the key layout itself
is a published standard and changes only through the Rohingya Language Institute. Changes are listed in
[`CHANGELOG.md`](CHANGELOG.md).

## Licence and credit

Free and open source under the **MIT License** ([`LICENSE`](LICENSE)). Anyone may use, change and share the code;
every copy must keep the copyright notice crediting **Shofi Alom**.

Credits:

- Word list: Shofi Alom, in collaboration with the Rohingya National Education Board (RNEB)
- Typeface: Noto Sans Hanifi Rohingya, by Google, licensed under the SIL Open Font License, Version 1.1
  ([`desktop/fonts/OFL.txt`](desktop/fonts/OFL.txt))

The names "RLI", "RLI Rohingya Phonetic" and "Rohingya Language Institute" identify the keyboards published by the
Institute and are not granted by the licence.

---

© 2026 Shofi Alom, Founder of the Rohingya Language Institute.
