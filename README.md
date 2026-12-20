# RLI Rohingya Keyboards

**The official keyboards of the Rohingya Language Institute for the Rohingya Script (Hanifi Rohingya).**

Designed and built by **Shofi Alom**, Founder of the Rohingya Language Institute and Electrical Engineering Student.
[www.shofialom.com](https://www.shofialom.com) · [www.rohingyalanguageinstitute.org](https://www.rohingyalanguageinstitute.org)

---

## About the script

The Rohingya Script, also known as **Hanifi Rohingya**, is the alphabet of the Rohingya language. It is written
from right to left and is encoded in Unicode in the block **Hanifi Rohingya, U+10D00 to U+10D3F**.

## About the keyboard

**RLI Rohingya Phonetic** is a **QWERTY-based phonetic keyboard**: every Rohingya letter sits on the English (US
QWERTY) key that has the same or the closest sound. Anyone who can type English can type Rohingya at once.

| Key | Types | | Key | Types |
| --- | --- | --- | --- | --- |
| B | 𐴁 Ba | | K | 𐴑 Ka |
| M | 𐴔 Ma | | S | 𐴏 Sa |
| N | 𐴕 Na | | L | 𐴓 La |

- **Shift** gives the second letter or mark of a key (Thossi, Tela, Har Bhai, Taana, Sakin, Nakhon Na, Kinna Wa,
  Kinna Ya and more).
- **Sakin** is added automatically at the end of a word, following the Institute's Sakin rule.
- The number row types **Rohingya digits** (𐴰 to 𐴹).
- **Right Alt** (AltGr, or Option on a Mac) types English, so a quick English word never needs a keyboard switch.
- **One layout on every device**: Windows, macOS, Linux, Android, iPhone and iPad.

## What is in this repository

This first release holds the computer keyboard for Windows, macOS and Linux. The Android, iPhone and iPad, browser
and other RLI keyboards will be added here under the same licence, all with one layout and one typing engine.

| Folder | Contents |
| --- | --- |
| `engine-rust/rsk-core` | The typing engine (Rust): spelling rules, automatic Sakin, word suggestions. No network, no storage, no unsafe code. |
| `desktop/layout` | The layout (`layoutD.json`) and the generators for every system's layout file. |
| `desktop/rsk-desktop` | The engine as a library for the Windows, macOS and Linux keyboards. |
| `desktop/windows` | Windows keyboard (Text Services Framework, C++), Settings app, installer and signing scripts. |
| `desktop/mac` | macOS keyboard layout and input method (Swift), installer. |
| `desktop/linux` | Linux IBus engine (C), m17n and XKB files, Debian package. |
| `desktop/tests` | Checks every key of every edition against the layout. |
| `docs` | Key reference ([`layout.md`](docs/layout.md)), privacy policy and website pages. |

Full key reference: [`docs/layout.md`](docs/layout.md). How to build and test: [`desktop/README.md`](desktop/README.md).
Contributing: [`CONTRIBUTING.md`](CONTRIBUTING.md). Security: [`SECURITY.md`](SECURITY.md). Changes: [`CHANGELOG.md`](CHANGELOG.md).

**Word list:** the suggestion word list of the Rohingya National Education Board (RNEB) is not part of this public
source. Builds from this source type the same but offer no word suggestions
([details](engine-rust/rsk-core/data/README.md)). The official RLI installers include the RNEB list.

## Privacy

The keyboard has no network code. Nothing you type is stored or sent anywhere.
[Privacy policy](docs/privacy.md).

## Licence and credit

Free and open source under the **MIT License** ([`LICENSE`](LICENSE)). Anyone may use, change and share the code;
every copy must keep the copyright notice crediting **Shofi Alom**.

The font in `desktop/fonts` is Google's Noto Sans Hanifi Rohingya, unchanged, under the SIL Open Font License
([`desktop/fonts/OFL.txt`](desktop/fonts/OFL.txt)). The names "RLI", "RLI Rohingya Phonetic" and "Rohingya Language
Institute" identify the official keyboards and are not granted by the licence.
