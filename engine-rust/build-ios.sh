#!/bin/sh
# Builds the Rust engine for iPhone and iPad and packs it as ios/RskCore.xcframework.
# Run on a Mac with Xcode and these rustup targets: aarch64-apple-ios aarch64-apple-ios-sim x86_64-apple-ios
set -e
cd "$(dirname "$0")/rsk-ffi"
for t in aarch64-apple-ios aarch64-apple-ios-sim x86_64-apple-ios; do
  cargo build --release --target "$t"
done
mkdir -p target/sim
lipo -create target/aarch64-apple-ios-sim/release/librsk_ffi.a target/x86_64-apple-ios/release/librsk_ffi.a \
  -output target/sim/librsk_ffi.a
OUT=../../ios/RskCore.xcframework
rm -rf "$OUT"
xcodebuild -create-xcframework \
  -library target/aarch64-apple-ios/release/librsk_ffi.a -headers include \
  -library target/sim/librsk_ffi.a -headers include \
  -output "$OUT"
echo "done: $OUT"
