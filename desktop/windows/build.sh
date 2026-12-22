#!/bin/bash
# Builds RLI Rohingya Phonetic for Windows: the TSF keyboard DLL for 64-bit and 32-bit apps
# (MinGW + the Rust engine), then the installer with NSIS.
# Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute.
set -e
H=$(cd "$(dirname "$0")" && pwd); cd "$H/.."
for T in x86_64 i686; do
  cargo build --release -q --target $T-pc-windows-gnu -p rsk-desktop
done
cd "$H"
mkdir -p out
for T in x86_64 i686; do
  $T-w64-mingw32-windres icon.rc -O coff -o out/icon-$T.res
  $T-w64-mingw32-g++ -O2 -std=c++17 -shared -static -static-libgcc -static-libstdc++ -municode -Wall \
    -o out/RLIRohingyaPhonetic-$T.dll tip.cpp out/icon-$T.res tip.def ../target/$T-pc-windows-gnu/release/librsk_desktop.a \
    -lole32 -loleaut32 -luuid -ladvapi32 -lgdi32 -luser32 -lws2_32 -luserenv -lntdll -lbcrypt -Wl,--gc-sections -s
done
# Settings app (Start menu): word suggestions and line direction on/off
x86_64-w64-mingw32-windres settings.rc -O coff -o out/settings.res
x86_64-w64-mingw32-g++ -O2 -std=c++17 -municode -mwindows -static -Wall -o out/RLIRohingyaPhoneticSettings.exe \
  settings.cpp out/settings.res -lcomctl32 -lshell32 -ladvapi32 -lgdi32 -luser32 -s
# Language helper (no window): puts the keyboard in the person's Windows keyboard list with Windows' own functions
# (input.dll InstallLayoutOrTip) and checks it is there (EnumEnabledLayoutOrTip). Setup runs it as administrator
# and, through Explorer, as the signed-in person; the Run key runs it at each sign-in until it has succeeded once.
x86_64-w64-mingw32-g++ -O2 -std=c++17 -municode -mwindows -static -Wall -o out/RLIRohingyaPhoneticAddLanguage.exe \
  addlang.cpp out/settings.res -lshell32 -ladvapi32 -s
# Signing (optional): RLI_SIGN=<script that signs one file>, e.g. sign/sign-osslsigncode.sh or sign/sign-jsign.sh.
# Every file is signed: both keyboard files, the Settings app, the language helper, then (inside makensis) the uninstaller and Setup.
if [ -n "${RLI_SIGN:-}" ]; then
  for f in out/RLIRohingyaPhonetic-x86_64.dll out/RLIRohingyaPhonetic-i686.dll out/RLIRohingyaPhoneticSettings.exe out/RLIRohingyaPhoneticAddLanguage.exe; do "$RLI_SIGN" "$f"; done
  # NSIS helper files that Setup unpacks and runs: signed copies replace NSIS's own (the Store wants every PE signed)
  NSISPLUG=${NSISPLUG:-/usr/share/nsis/Plugins/x86-unicode}; mkdir -p out/plugins
  for p in System nsExec nsDialogs; do cp "$NSISPLUG/$p.dll" out/plugins/; "$RLI_SIGN" out/plugins/$p.dll; done
  makensis -V2 "-X!addplugindir /x86-unicode $PWD/out/plugins" "-DSIGN=$RLI_SIGN" installer.nsi
else
  makensis -V2 installer.nsi
fi
ls -la out/*.dll out/*.exe
# Test programs (run on Windows): engine answers for every key, and the real TSF typing test
x86_64-w64-mingw32-gcc -O2 -static -o out/vktest.exe test/vktest.c ../target/x86_64-pc-windows-gnu/release/librsk_desktop.a -lws2_32 -luserenv -lntdll -lbcrypt
x86_64-w64-mingw32-g++ -O2 -std=c++17 -static -o out/tsftest.exe test/tsftest.cpp -lole32 -luuid -lgdi32
