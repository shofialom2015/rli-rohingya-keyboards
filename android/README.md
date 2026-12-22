# RLI Rohingya Phonetic Keyboard for Android

The Android keyboard app (phones and tablets, Android 7.0 or later), with the same layout and the same typing engine
as every other edition.

Designed, developed, and built by **Shofi Alom**\
Founder of the Rohingya Language Institute | Senior Electrical Engineering Student, Western Michigan University | Software Developer | Rohingya Linguist and Advocate\
Published by Shofi Alom\
[www.shofialom.com](https://www.shofialom.com) · [www.rohingyalanguageinstitute.org](https://www.rohingyalanguageinstitute.org)

| Path | Contents |
| --- | --- |
| `app/src/main/java/.../RohingyaIme.java` | The input method service: typing, word suggestions, right-to-left line starts. |
| `app/src/main/java/.../KeyboardView.java` | Keys, pages, hold menus, emoji panel and key preview. |
| `app/src/main/java/.../Engine.java` | Bridge to the Rust engine (`librsk.so`), with a plain fallback if the library cannot load. |
| `app/src/main/java/.../Bidi.java` | Right-to-left start of new lines in Rohingya text. |
| `app/src/main/java/.../SetupActivity.java` | Setup screens, manual, privacy policy, terms and about page (`assets/app.html`). |
| `app/src/main/java/.../Stats.java` | Anonymous usage statistics over HTTPS (see the privacy section of the main README). |
| `app/src/main/assets/` | App pages, emoji data and the RLI Sans font with its licence. |

The typing engine is `engine-rust/rsk-core`; its JNI bridge for this app is `engine-rust/rsk-android`.

## Building

Needs the Android SDK, NDK r27 and Rust with the Android targets
(`rustup target add aarch64-linux-android armv7-linux-androideabi x86_64-linux-android i686-linux-android`).

```sh
ANDROID_NDK_HOME=/path/to/ndk sh engine-rust/build-android.sh   # builds librsk.so into app/src/main/jniLibs
cd android && ./gradlew assembleDebug                            # app/build/outputs/apk/debug/
```

Release builds are signed only when `RLS_KEYSTORE_PROPS` points at a properties file kept outside the repository. No
keystore, password or signing key is stored in this repository.

## Word suggestions

The word list is not part of this repository (see the main README). Builds from this source type exactly the same
but offer no word suggestions.
