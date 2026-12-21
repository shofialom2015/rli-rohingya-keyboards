# Changelog

## Unreleased

Maintenance only; the keyboard types exactly as in 2.0.0.

- The C interface of the engine library now marks its pointer-taking functions `unsafe` and documents what the
  caller must guarantee. The exported symbols and the C header are unchanged.
- Rust code formatted with `rustfmt` and free of `clippy` warnings; Python scripts formatted and checked with `ruff`.
- Build and test shell scripts quote every path, so they also work from folders whose names contain spaces; all
  scripts pass `shellcheck`.
- Continuous integration checks formatting and lint on every pull request.

## 2.0.0 (December 2026)

First public release of RLI Rohingya Phonetic for computers.

- Windows 10 and 11: Text Services Framework keyboard for 64-bit and 32-bit programs, word suggestions, automatic
  line direction, Settings app and installer (silent install supported).
- macOS 11 or later: input method and keyboard layout bundle.
- Linux: IBus engine, m17n input method, XKB layout and GNOME on-screen keyboard.
- Layout 1.0: QWERTY-based phonetic layout, automatic Sakin, Rohingya digits, mirrored brackets, English on
  AltGr / Option.
- Font: Google's Noto Sans Hanifi Rohingya, unchanged.
