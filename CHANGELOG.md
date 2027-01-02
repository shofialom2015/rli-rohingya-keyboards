# Changelog

## Unreleased

### Changed (Windows, 2.0.21)

- The keyboard stands under its own language, Rohingya, after English, and shows the new name.
- Word, Excel and PowerPoint: the line starts from the right, letters join in RLI Sans, tone marks stay visible, English
  keeps its own font, and digits and signs keep their place beside Rohingya.
- The Start menu's search, Settings, text boxes and a browser: the first letter is laid out from the right. The keyboard
  stays out of password boxes.
- Windows on Arm: the keyboard works in programs of both kinds.
- Setup keeps a font that a person installed themselves, puts it back on removal, and works when another right-to-left
  language was there first.
- The build stops if a release holds anything of the test recorder or asks Windows for network functions.
- Typing tests on real Windows machines (`.github/workflows/windows-tests.yml`).

### Changed (layout of 29 December 2026: Windows, macOS and Linux)

- Sakin moved from Shift+Q to Shift+S, and Tela from Shift+E to Shift+F. Shift+Q and Shift+E type nothing.
- Font: RLI Sans 1.002, which also places any number of tone marks on a letter in Word.

### Changed (typing engine, every edition built from it)

- The automatic Sakin is added only in a word that has a vowel sign.

### Changed (name)

- The keyboard is now named **Rohingya Phonetic Keyboard**. The earlier name was "RLI Rohingya Phonetic Keyboard". The
  documentation uses the new name; it follows inside each edition in a coming version.
- iPhone and iPad 1.0.1 (build 14): the app uses the new name. The Home Screen, Settings and the globe-key list show the
  short form "Rohingya Phonetic".
- Browser extension, Chromebook input method and Keyman keyboard 1.5: the source uses the new name, with the short form
  in toolbars and keyboard lists. Ids and package file names are unchanged.

### Added

- Android keyboard app (build 47) with its engine bridge `engine-rust/rsk-android`.
- iPhone and iPad keyboard app with its engine interface `engine-rust/rsk-ffi` and `build-ios.sh`.
- Browser extension (Chrome, Edge, Brave, Opera, Vivaldi, Firefox, Safari), Chromebook input method and Keyman
  keyboard, version 1.3.5.
- Continuous integration for the new engine crates and for the browser and Chromebook editions.

### Fixed (browser extension, 1.3.5)

- Word suggestions and notices keep working after the browser stops the idle background worker and starts it again.

### Changed (computers, 2.0.9)

- The Sakin key types a Sakin wherever it is pressed. Automatic Sakin is unchanged.
- Font: RLI Sans 1.000 (based on Noto Sans Hanifi Rohingya 2.102, SIL Open Font License 1.1) replaces the unchanged
  Noto font.
- Credit and publisher wording: designed, developed, built and published by Shofi Alom.
- Windows: a helper adds the keyboard to the language list reliably; upgrades replace files in use without a restart.

### Maintenance

- The C interface of the engine library now marks its pointer-taking functions `unsafe` and documents what the
  caller must guarantee. The exported symbols and the C header are unchanged.
- Rust code formatted with `rustfmt` and free of `clippy` warnings; Python scripts formatted and checked with `ruff`.
- Build and test shell scripts quote every path, so they also work from folders whose names contain spaces; all
  scripts pass `shellcheck`.
- Continuous integration checks formatting and lint on every pull request.

## 2.0.0 (December 2026)

First public release of RLI Rohingya Phonetic Keyboard for computers.

- Windows 10 and 11: Text Services Framework keyboard for 64-bit and 32-bit programs, word suggestions, automatic
  line direction, Settings app and installer (silent install supported).
- macOS 11 or later: input method and keyboard layout bundle.
- Linux: IBus engine, m17n input method, XKB layout and GNOME on-screen keyboard.
- Layout 1.0: QWERTY-based phonetic layout, automatic Sakin, Rohingya digits, mirrored brackets, English on
  AltGr / Option.
- Font: Google's Noto Sans Hanifi Rohingya, unchanged.
