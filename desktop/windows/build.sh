#!/bin/bash
# Builds Rohingya Phonetic Keyboard for Windows: the TSF keyboard DLL for 64-bit and 32-bit apps
# (MinGW + the Rust engine), then the installer with NSIS.
# Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute.
#
# bash build.sh             everything: programs, then the installer
# bash build.sh programs    only the programs, plus the uninstaller as a file of its own in out/to-sign/, for a signing
#                           service that signs files between the two steps (see .github/workflows/windows-installer.yml)
# bash build.sh installer   only the installer, from the (signed) files in out/signed/
# RLI_RECORDER=1 makes a measuring build for the typing trials: it can write down what it did, so it is never released.
set -e
STEP=${1:-all}
case "$STEP" in all|programs|installer) ;; *) echo "usage: build.sh [programs|installer]" >&2; exit 2 ;; esac
H=$(cd "$(dirname "$0")" && pwd); cd "$H/.."
PROGRAMS="RLIRohingyaPhonetic-x86_64.dll RLIRohingyaPhonetic-i686.dll RLIRohingyaPhoneticSettings.exe RLIRohingyaPhoneticAddLanguage.exe add-language.ps1"
# The two files for Windows on Arm are in every step when build-arm64.sh made them.
ARM_PROGRAMS="RLIRohingyaPhonetic-aarch64.dll RLIRohingyaPhonetic-arm64x.dll"
if [ "$STEP" = installer ]; then
  cd "$H"
  for f in $PROGRAMS Uninstall.exe; do
    [ -f "out/signed/$f" ] || { echo "build.sh installer: out/signed/$f is missing" >&2; exit 1; }
  done
  for f in $ARM_PROGRAMS; do
    if [ ! -f "out/signed/$f" ] && [ "${RLI_ARM64:-}" = required ]; then echo "build.sh installer: out/signed/$f is missing" >&2; exit 1; fi
    rm -f "out/$f"   # never an unsigned copy left by the step before
    if [ -f "out/signed/$f" ]; then cp -f "out/signed/$f" "out/$f"; fi
  done
  for f in $PROGRAMS; do cp -f "out/signed/$f" "out/$f"; done
  makensis -V2 -INPUTCHARSET UTF8 "-DUNINSTALLER_IN=out/signed/Uninstall.exe" installer.nsi
  ls -la out/*.dll out/*.exe
  exit 0
fi
# The static library alone: only then does the release profile's link-time optimisation apply, which leaves out the
# parts of Rust's standard library that the engine does not use, the network functions among them.
for T in x86_64 i686; do
  cargo rustc --release -q --target $T-pc-windows-gnu -p rsk-desktop --crate-type staticlib
done
cd "$H"
mkdir -p out
for T in x86_64 i686; do
  WHICH=(); if [ "$T" = i686 ]; then WHICH=(-DRLI_32BIT); fi
  $T-w64-mingw32-windres "${WHICH[@]}" icon.rc -O coff -o out/icon-$T.res
  $T-w64-mingw32-g++ -O2 -std=c++17 -shared -static -static-libgcc -static-libstdc++ -municode -Wall \
    ${RLI_RECORDER:+-DRLI_RECORDER} -o out/RLIRohingyaPhonetic-$T.dll tip.cpp out/icon-$T.res tip.def ../target/$T-pc-windows-gnu/release/librsk_desktop.a \
    -lole32 -loleaut32 -luuid -ladvapi32 -lgdi32 -luser32 -lntdll -lsynchronization -Wl,--gc-sections -s
done
# The build stops here if a keyboard file holds anything of the fault-finding recorder or asks Windows for network
# functions: the keyboard records no keys and reaches no network.
for T in x86_64 i686; do
  F=out/RLIRohingyaPhonetic-$T.dll
  S=$(strings -a "$F"; strings -a -el "$F")
  if [ -z "${RLI_RECORDER:-}" ] && grep -qE 'trace-on|trace\.txt|word-plain|route-trial' <<<"$S"; then echo "$F: the recorder is in the build" >&2; exit 1; fi
  I=$($T-w64-mingw32-objdump -p "$F" | grep -i 'DLL Name:')
  if grep -qiE 'DLL Name: (ws2_32|wsock32|winhttp|wininet|urlmon|dnsapi|iphlpapi)\.dll' <<<"$I"; then echo "$F: network functions in the build" >&2; exit 1; fi
  echo "$F: no recorder, no network functions; Windows parts it uses: $(awk '{printf "%s ", $NF}' <<<"$I")"
done
# Settings app (Start menu): word suggestions and line direction on/off
x86_64-w64-mingw32-windres settings.rc -O coff -o out/settings.res
x86_64-w64-mingw32-g++ -O2 -std=c++17 -municode -mwindows -static -Wall -o out/RLIRohingyaPhoneticSettings.exe \
  settings.cpp out/settings.res -lcomctl32 -lshell32 -ladvapi32 -lgdi32 -luser32 -s
# Language helper (no window): puts the keyboard in the person's Windows keyboard list with Windows' own functions
# (input.dll InstallLayoutOrTip) and checks it is there (EnumEnabledLayoutOrTip). Setup runs it as administrator
# and, through Explorer, as the signed-in person; the Run key runs it at each sign-in until it has succeeded once.
x86_64-w64-mingw32-windres addlang.rc -O coff -o out/addlang.res
x86_64-w64-mingw32-g++ -O2 -std=c++17 -municode -mwindows -static -Wall -o out/RLIRohingyaPhoneticAddLanguage.exe \
  addlang.cpp out/addlang.res -lshell32 -ladvapi32 -lgdi32 -luser32 -lbcrypt -s
# Windows on Arm: the ARM64 keyboard file and the Arm64X forwarder, built (and signed) before Setup is packed so
# that Setup carries them. Without the tools the step is skipped with a message and Setup is packed without them;
# RLI_ARM64=required makes a missing tool an error, which is how a release is built.
bash "$H/build-arm64.sh"
# The PowerShell helper goes into Setup from out/, so a signed copy never changes the source file.
cp add-language.ps1 out/add-language.ps1

# Signing (optional): RLI_SIGN=<script that signs one file>, e.g. sign/sign-osslsigncode.sh or sign/sign-jsign.sh.
# Every file is signed: both keyboard files, the Settings app, the language helper, then (inside makensis) the uninstaller and Setup.
if [ -n "${RLI_SIGN:-}" ]; then
  for f in out/RLIRohingyaPhonetic-x86_64.dll out/RLIRohingyaPhonetic-i686.dll out/RLIRohingyaPhoneticSettings.exe out/RLIRohingyaPhoneticAddLanguage.exe out/add-language.ps1; do "$RLI_SIGN" "$f"; done
  # NSIS helper files that Setup unpacks and runs: signed copies replace NSIS's own (the Store wants every PE signed)
  NSISPLUG=${NSISPLUG:-/usr/share/nsis/Plugins/x86-unicode}; mkdir -p out/plugins
  for p in System nsExec nsDialogs; do cp "$NSISPLUG/$p.dll" out/plugins/; "$RLI_SIGN" out/plugins/$p.dll; done
  makensis -V2 -INPUTCHARSET UTF8 "-X!addplugindir /x86-unicode $PWD/out/plugins" "-DSIGN=$RLI_SIGN" installer.nsi
elif [ "$STEP" = programs ]; then
  # A first run of makensis only to get the uninstaller as a file; the Setup it makes is not used.
  rm -rf out/to-sign; mkdir -p out/to-sign
  makensis -V2 -INPUTCHARSET UTF8 "-DUNINSTALLER_OUT=out/to-sign/Uninstall.exe" installer.nsi
  rm -f out/*-Windows-Setup.exe
  for f in $PROGRAMS $ARM_PROGRAMS; do if [ -f "out/$f" ]; then cp -f "out/$f" out/to-sign/; fi; done
else
  makensis -V2 -INPUTCHARSET UTF8 installer.nsi
fi
ls -la out/*.dll out/*.exe
# Test programs (run on Windows): engine answers for every key, the real TSF typing test, and what DirectWrite draws
x86_64-w64-mingw32-gcc -O2 -static -o out/vktest.exe test/vktest.c ../target/x86_64-pc-windows-gnu/release/librsk_desktop.a -lntdll -lsynchronization
x86_64-w64-mingw32-g++ -O2 -std=c++17 -static -municode -o out/tsftest.exe test/tsftest.cpp -lole32 -luuid -lgdi32
x86_64-w64-mingw32-g++ -O2 -std=c++17 -static -Wall -o out/dwfallback.exe test/dwfallback.cpp -ldwrite -lole32 -luuid
x86_64-w64-mingw32-g++ -O2 -std=c++17 -static -Wall -o out/fontroute.exe test/fontroute.cpp -ldwrite -lole32 -luuid
