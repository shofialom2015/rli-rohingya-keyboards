# Rohingya Phonetic Keyboard for Mac, App Store edition

The Mac side of the App Store app "Rohingya Phonetic Keyboard" for iPhone and iPad: one App Store listing, and on a
Mac the download is this Mac app. It carries the same layout and the same typing engine as every other edition.

Designed, developed, and built by **Shofi Alom**\
Founder of the Rohingya Language Institute | Senior Electrical Engineering Student, Western Michigan University | Software Developer | Rohingya Linguist and Advocate\
Published by Shofi Alom\
[www.shofialom.com](https://www.shofialom.com) · [www.rohingyalanguageinstitute.org](https://www.rohingyalanguageinstitute.org)

## What it is

A writing window. The keys of the Mac type Rohingya Script in it, in the RLI Sans font and from right to left, with
automatic Sakin. A key chart shows the character each key types at the moment, as the Keyboard Viewer of macOS does.
The text is copied or shared into other programs.

Apple does not distribute keyboards for the whole Mac through the Mac App Store, so this edition does not add a
keyboard to macOS. The keyboard for every program on the Mac is the signed and notarised installer in
[`desktop/mac`](../desktop/mac); the Help window of this app points to it.

| Path | Contents |
| --- | --- |
| `Sources/Engine.swift` | Bridge to the typing engine (`desktop/rsk-desktop`, C interface `desktop/mac/rsk.h`). |
| `Sources/WritingView.swift` | The writing area: key presses go to the engine, the edit it answers is made in the text. |
| `Sources/KeyTable.swift`, `Sources/KeyChartView.swift` | The key chart. Every key face is asked from the engine. |
| `Sources/MainWindowController.swift`, `Sources/AppDelegate.swift` | Window, menus and actions. |
| `Sources/HelpWindowController.swift`, `Sources/Style.swift` | Help window, colours, links and fixed texts. |
| `Tests/SelfTest.swift` | Check of every key (`--selftest`) and pictures of the windows (`--pictures`). Compiled into test builds only (`TEST_BUILD=1`), never into the App Store build. |
| `AppIcon.iconset`, `tools/make_icon.py` | The Mac icon, made from the artwork of the iPhone and iPad app. |
| `build.sh` | Builds the app for Apple silicon and Intel; signs it for the App Store when the publisher sets his identities. |

## Privacy

The app runs in Apple's App Sandbox with no further permission: no network access, no access to files, no camera, no microphone. Typed
text is kept in memory only. It is never stored and never sent, and the writing assistance of macOS is switched off
for it. Three settings are remembered on the Mac: the size of the text, whether the key chart is shown, and the
position of the window. Because the text is not stored, the app asks before it closes while text is still there.

## Building and checking

On a Mac with the Xcode command line tools and Rust:

```sh
TEST_BUILD=1 bash mac-app/build.sh
python3 desktop/mac/test/make-expect.py /tmp/expect.json
python3 mac-app/test/make_test_file.py /tmp/expect.json desktop/layout/layoutD.json /tmp/test.json
"mac-app/build/Rohingya Phonetic Keyboard.app/Contents/MacOS/RohingyaPhoneticKeyboard" --selftest < /tmp/test.json
```

The check presses every key of the locked layout in the real writing area and on the real key chart and ends with
`RESULT: PASS`. The workflow `.github/workflows/mac-app.yml` does the same on clean Mac machines.

No team identifier, certificate or provisioning profile is stored in this repository.

## Word suggestions

The App Store build takes the suggestion word list from the file named in `WORDS` (see `build.sh`) and refuses to
build without it.
