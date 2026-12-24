#!/bin/bash
# Builds RLI Rohingya Phonetic for Windows: the TSF keyboard DLL for 64-bit and 32-bit apps
# (MinGW + the Rust engine), then the installer with NSIS.
# Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute.
#
# bash build.sh             everything: programs, then the installer (as before)
# bash build.sh programs    only the programs, plus the uninstaller as a file of its own in out/to-sign/, for a signing
#                           service that signs files between the two steps (see .github/workflows/windows-installer.yml)
# bash build.sh installer   only the installer, from the (signed) files in out/signed/
set -e
STEP=${1:-all}
case "$STEP" in all|programs|installer) ;; *) echo "usage: build.sh [programs|installer]" >&2; exit 2 ;; esac
H=$(cd "$(dirname "$0")" && pwd); cd "$H/.."
PROGRAMS="RLIRohingyaPhonetic-x86_64.dll RLIRohingyaPhonetic-i686.dll RLIRohingyaPhoneticSettings.exe RLIRohingyaPhoneticAddLanguage.exe"
if [ "$STEP" = installer ]; then
  cd "$H"
  for f in $PROGRAMS Uninstall.exe; do
    [ -f "out/signed/$f" ] || { echo "build.sh installer: out/signed/$f is missing" >&2; exit 1; }
  done
  for f in $PROGRAMS; do cp -f "out/signed/$f" "out/$f"; done
  makensis -V2 "-DUNINSTALLER_IN=out/signed/Uninstall.exe" installer.nsi
  ls -la out/*.dll out/*.exe
  exit 0
fi
for T in x86_64 i686; do
  cargo build --release -q --target $T-pc-windows-gnu -p rsk-desktop
done
cd "$H"
mkdir -p out
for T in x86_64 i686; do
  $T-w64-mingw32-windres icon.rc -O coff -o out/icon-$T.res
  $T-w64-mingw32-g++ -O2 -std=c++17 -shared -static -static-libgcc -static-libstdc++ -municode -Wall \
    -o out/RLIRohingyaPhonetic-$T.dll tip.cpp out/icon-$T.res tip.def ../target/$T-pc-windows-gnu/release/librsk_desktop.a \
    -lole32 -loleaut32 -luuid -ladvapi32 -lgdi32 -luser32 -lws2_32 -luserenv -lntdll -lsynchronization -lbcrypt -Wl,--gc-sections -s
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
elif [ "$STEP" = programs ]; then
  # A first run of makensis only to get the uninstaller as a file; the Setup it makes is not used.
  rm -rf out/to-sign; mkdir -p out/to-sign
  makensis -V2 "-DUNINSTALLER_OUT=out/to-sign/Uninstall.exe" installer.nsi
  rm -f out/*-Windows-Setup.exe
  for f in $PROGRAMS; do cp -f "out/$f" out/to-sign/; done
else
  makensis -V2 installer.nsi
fi
ls -la out/*.dll out/*.exe
# Test programs (run on Windows): engine answers for every key, and the real TSF typing test
x86_64-w64-mingw32-gcc -O2 -static -o out/vktest.exe test/vktest.c ../target/x86_64-pc-windows-gnu/release/librsk_desktop.a -lws2_32 -luserenv -lntdll -lsynchronization -lbcrypt
x86_64-w64-mingw32-g++ -O2 -std=c++17 -static -o out/tsftest.exe test/tsftest.cpp -lole32 -luuid -lgdi32
