# Contributing

Thank you for helping the Rohingya Script keyboards. RLI Rohingya Phonetic Keyboard is designed, developed, published and
maintained by Shofi Alom, Founder of the Rohingya Language Institute.

## Reporting a problem

Open an issue with:

- the edition, system and version (for example Windows 11 24H2, Android 15, iOS 26, Chrome 143),
- the program you were typing in,
- the keys you pressed, what appeared, and what you expected.

## The layout

The key layout (`desktop/layout/layoutD.json`, layout 1.0) is a published standard: one layout on every device.
Pull requests that move, add or remove keys are not accepted. Proposals for a future layout version are welcome as
issues and are decided by the publisher, Shofi Alom.

## Code changes

1. Keep every edition generated from the layout files; never edit generated files by hand
   (`keymap.rs`, `.klc`, `.keylayout`, XKB, m17n, `docs/layout.md`, `browser/shared/rli-data.js`, the Keyman source).
2. Run the tests before opening a pull request:

   ```sh
   cd engine-rust/rsk-core && cargo test
   cd ../../desktop && cargo test -p rsk-desktop && cargo build --release -p rsk-desktop && python3 tests/verify_all.py
   cd ../browser && python3 tools/gen.py && python3 tools/build.py && node tests/random-penetration.cjs engine 60
   ```

   The browser tests are listed in [`browser/tests/README.md`](browser/tests/README.md). Android and iPhone builds are
   described in [`android/README.md`](android/README.md) and [`ios/README.md`](ios/README.md).

3. Keep the code formatted and free of lint warnings (the same checks run on every pull request):

   ```sh
   (cd engine-rust/rsk-core && cargo fmt --check && cargo clippy --all-targets -- -D warnings)
   (cd engine-rust/rsk-ffi && cargo fmt --check && cargo clippy --all-targets -- -D warnings)
   (cd engine-rust/rsk-android && cargo fmt --check && cargo clippy --all-targets -- -D warnings)
   (cd desktop && cargo fmt --check && cargo clippy -p rsk-desktop --all-targets -- -D warnings)
   ruff check . && ruff format --check .
   git ls-files '*.sh' | xargs shellcheck
   ```

4. Never send typed text anywhere, never add hidden characters, and never commit signing keys, passwords or the word
   list.
5. By contributing, you agree that your contribution is licensed under the MIT License of this repository.

## Writing

Use formal, plain English. Call the script the Rohingya Script (Unicode name: Hanifi Rohingya).
