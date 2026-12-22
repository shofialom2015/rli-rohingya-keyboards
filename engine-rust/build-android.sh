#!/bin/sh
# Builds the Rust engine for Android and places librsk.so in android/app/src/main/jniLibs.
# Needs: rustup targets (aarch64-linux-android armv7-linux-androideabi x86_64-linux-android i686-linux-android)
# and ANDROID_NDK_HOME pointing at an NDK (r27 or newer).
set -e
cd "$(dirname "$0")/rsk-android"
: "${ANDROID_NDK_HOME:?set ANDROID_NDK_HOME to the NDK folder}"
HOST=$(basename "$(find "$ANDROID_NDK_HOME/toolchains/llvm/prebuilt" -mindepth 1 -maxdepth 1 -type d | head -1)")
BIN="$ANDROID_NDK_HOME/toolchains/llvm/prebuilt/$HOST/bin"
API=24
mkdir -p .cargo
cat > .cargo/config.toml <<CFG
[target.aarch64-linux-android]
rustflags = ["-C", "link-arg=-Wl,-z,max-page-size=16384"]
linker = "$BIN/aarch64-linux-android$API-clang"
[target.armv7-linux-androideabi]
linker = "$BIN/armv7a-linux-androideabi$API-clang"
[target.x86_64-linux-android]
rustflags = ["-C", "link-arg=-Wl,-z,max-page-size=16384"]
linker = "$BIN/x86_64-linux-android$API-clang"
[target.i686-linux-android]
linker = "$BIN/i686-linux-android$API-clang"
CFG
J=../../android/app/src/main/jniLibs
for pair in aarch64-linux-android:arm64-v8a armv7-linux-androideabi:armeabi-v7a x86_64-linux-android:x86_64 i686-linux-android:x86; do
  t=${pair%%:*}; abi=${pair##*:}
  cargo build --release --target "$t"
  mkdir -p "$J/$abi"; cp "target/$t/release/librsk.so" "$J/$abi/"
done
echo "done: $J"
