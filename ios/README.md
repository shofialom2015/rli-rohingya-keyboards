# RLI Rohingya Phonetic Keyboard for iPhone and iPad

The iPhone and iPad keyboard app, with the same layout and the same typing engine as every other edition.

Designed, developed, and built by **Shofi Alom**\
Founder of the Rohingya Language Institute | Senior Electrical Engineering Student, Western Michigan University | Software Developer | Rohingya Linguist and Advocate\
Published by Shofi Alom\
[www.shofialom.com](https://www.shofialom.com) · [www.rohingyalanguageinstitute.org](https://www.rohingyalanguageinstitute.org)

| Folder | Contents |
| --- | --- |
| `Keyboard/` | The keyboard extension. It does not ask for Full Access and has no network access. |
| `Shared/` | Code used by the keyboard and the app: keys and pages (`KeyboardView.swift`), emoji panel, and the bridge to the Rust engine (`Engine.swift`). |
| `App/` | The app: setup screens, manual, privacy policy, terms and about page, a built-in self-test (`KeyboardTest.swift`) and anonymous usage statistics (`Stats.swift`, HTTPS). |
| `Resources/` | The RLI Sans font with its licence, and the app's pages (`app.html`). |
| `project.yml` | Project definition for [XcodeGen](https://github.com/yonaskolb/XcodeGen). |

The typing engine is `engine-rust/rsk-core`; its C interface for this app is `engine-rust/rsk-ffi`.

## Building

On a Mac with Xcode, Rust (`rustup target add aarch64-apple-ios aarch64-apple-ios-sim x86_64-apple-ios`) and
XcodeGen (`brew install xcodegen`):

```sh
bash engine-rust/build-ios.sh     # builds the engine as ios/RskCore.xcframework
cd ios && xcodegen generate       # writes RohingyaKeyboard.xcodeproj
open RohingyaKeyboard.xcodeproj   # choose your signing team, then build and run
```

No team identifier, certificate or provisioning profile is stored in this repository.

## Word suggestions

The word list is not part of this repository (see the main README). Builds from this source type exactly the same
but offer no word suggestions.
