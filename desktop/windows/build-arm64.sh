#!/bin/bash
# Builds the keyboard for Windows on Arm:
#   out/RLIRohingyaPhonetic-aarch64.dll   the keyboard for native ARM64 programs
#   out/RLIRohingyaPhonetic-arm64x.dll    Arm64X forwarder: one path for both kinds of 64-bit program. Windows sends
#                                         ARM64 programs to the -aarch64 file and x64 programs to the -x86_64 file.
# Tools: Zig 0.17.1 (C++ compiler and MinGW-w64), the Rust target aarch64-pc-windows-gnullvm, MinGW windres, Python 3.
#   python3 -m venv /opt/toolchains/zig-0.17.1 && /opt/toolchains/zig-0.17.1/bin/pip install ziglang==0.17.1
#   rustup target add aarch64-pc-windows-gnullvm
# Zig is looked for in $ZIG, then in /opt/toolchains/zig-0.17.1, then on the PATH.
# Without the tools the script says what is missing and ends without an error (RLI_ARM64=required makes that an error).
set -e
H=$(cd "$(dirname "$0")" && pwd); cd "$H"
TARGET=aarch64-pc-windows-gnullvm


skip() {
  # Arm files of an earlier build must not go into a Setup that this build did not make them for.
  rm -f out/RLIRohingyaPhonetic-aarch64.dll out/RLIRohingyaPhonetic-arm64x.dll
  echo "ARM64 build skipped: $1"
  [ "${RLI_ARM64:-}" = required ] && exit 1
  exit 0
}
if [ -z "${ZIG:-}" ]; then
  for z in /opt/toolchains/zig-0.17.1/lib/python3*/site-packages/ziglang/zig "$(command -v zig || true)"; do
    if [ -x "$z" ]; then ZIG=$z; break; fi
  done
fi
[ -n "${ZIG:-}" ] && [ -x "$ZIG" ] || skip "Zig 0.17.1 was not found (see the top of build-arm64.sh)"
[ -d "$(rustc --print target-libdir --target $TARGET 2>/dev/null)" ] || skip "the Rust target is missing (rustup target add $TARGET)"
command -v x86_64-w64-mingw32-windres >/dev/null || skip "x86_64-w64-mingw32-windres was not found"

# The same source gives the same files: the build time in the files is the time of the last commit.
if [ -z "${SOURCE_DATE_EPOCH:-}" ]; then SOURCE_DATE_EPOCH=$(git log -1 --format=%ct 2>/dev/null || echo 0); fi
export SOURCE_DATE_EPOCH

mkdir -p out/arm64
# Only the static library: the Rust DLL of this crate is not used and would need a linker of its own.
(cd .. && cargo rustc --release -q --target $TARGET -p rsk-desktop --crate-type staticlib)
ENGINE=../target/$TARGET/release/librsk_desktop.a
LIBS="-lole32 -loleaut32 -luuid -ladvapi32 -lgdi32 -luser32 -lntdll"

# The keyboard. -Wno-date-time: the trace line names the build time (fixed above).
x86_64-w64-mingw32-windres -DRLI_ARM64 icon.rc -O res -o out/arm64/icon-aarch64.res
"$ZIG" c++ -target aarch64-windows-gnu -O2 -std=c++17 -shared -municode -Wall -Wno-date-time -Wno-misleading-indentation \
  -o out/RLIRohingyaPhonetic-aarch64.dll tip.cpp out/arm64/icon-aarch64.res tip.def $ENGINE $LIBS -Wl,--gc-sections -s

# The forwarder: a file without code that holds only the four export names, once for each kind of program. It is made
# with Microsoft's own tools by Microsoft's documented steps ("Build Arm64X binaries", pure forwarder), because
# Windows refused the forwarder of another linker (measured on Windows 11 on Arm, 1 Jan 2027: error 193). The file
# kept in arm64x/ was made on a Windows 11 on Arm machine by the "forwarder" job of the candidate workflow, which
# also writes the steps and the file's fingerprint to its log and loads the file as an x64 and as an ARM64 program.
# A measuring run may hand in a forwarder it has just made by the same steps (RLI_FORWARDER); its export names are
# checked below like those of the kept file.
FORWARDER=${RLI_FORWARDER:-arm64x/RLIRohingyaPhonetic-arm64x.dll}
if [ -z "${RLI_FORWARDER:-}" ]; then
  echo "00e1aa6f48f1c890c5eb5705951efdcb33024e6d7a842f5e899ce0f2f6e1d2c2  $FORWARDER" | sha256sum -c - >/dev/null || { echo "$FORWARDER is not the checked file" >&2; exit 1; }
fi
cp $FORWARDER out/RLIRohingyaPhonetic-arm64x.dll

python3 tests/arm64/check-pe.py tip.def out/RLIRohingyaPhonetic-aarch64.dll out/RLIRohingyaPhonetic-arm64x.dll
# The same stop as for the other keyboard files: no recorder, no network functions.
F=out/RLIRohingyaPhonetic-aarch64.dll
S=$(strings -a $F; strings -a -el $F)
if grep -qE 'trace-on|trace\.txt|word-plain' <<<"$S"; then echo "$F: the recorder is in the build" >&2; exit 1; fi
if grep -qiE '^(ws2_32|wsock32|winhttp|wininet|urlmon|dnsapi|iphlpapi)\.dll$' <<<"$S"; then echo "$F: network functions in the build" >&2; exit 1; fi
echo "$F: no recorder, no network functions"

if [ -n "${RLI_SIGN:-}" ]; then
  for f in out/RLIRohingyaPhonetic-aarch64.dll out/RLIRohingyaPhonetic-arm64x.dll; do "$RLI_SIGN" "$f"; done
fi
# Test programs for an ARM64 Windows PC, the same as the x64 ones of build.sh
"$ZIG" cc -target aarch64-windows-gnu -O2 -s -o out/vktest-arm64.exe test/vktest.c $ENGINE -lntdll -lunwind
"$ZIG" c++ -target aarch64-windows-gnu -O2 -std=c++17 -municode -s -o out/tsftest-arm64.exe test/tsftest.cpp -lole32 -luuid -lgdi32 -luser32
ls -la out/RLIRohingyaPhonetic-aarch64.dll out/RLIRohingyaPhonetic-arm64x.dll
