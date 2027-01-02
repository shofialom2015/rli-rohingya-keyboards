# Windows Setup tests that run without Windows

Windows cannot run in the build container (Wine crashes), so the language step is tested against stand-ins.
They show the logic is right; they do not replace a test on a real PC.

- `addlang-sim/`: compiles the real `addlang.cpp` on Linux with a fake `input.dll` (InstallLayoutOrTip,
  EnumEnabledLayoutOrTip) and fake registry. 16 situations (clean PC, only one string form accepted,
  old "Private use" entry, English refused, everything refused, sign-in marker, remove).
  Run: `cd addlang-sim && g++ -std=c++17 -I. -o t test.cpp && ./t`
- `powershell-mock/test-add-language.ps1`: runs the real `add-language.ps1` in PowerShell 7 with mocked
  Windows language cmdlets, regsvr32 and registry. Cases: clean, stray, old24, second, norhg, had203, mixed,
  noen; modes: (install), user-norereg, user-done, remove.
  Run: `pwsh -File test-add-language.ps1 -Script ../../add-language.ps1 -Case clean [-Mode remove]`
- `wordtext/`: the plain-text checks the keyboard makes on text read from Word (`wordtext.h`): tone marks at the
  end of the text, Rohingya-only lines, Word's right-to-left run mark in WordOpenXML, and the stack heights used for
  the "At least" line spacing, checked against 4,104 letter-and-mark clusters shaped by HarfBuzz with RLI Sans
  (`stacks.txt`, made by `make-stacks.py`; no stack may be taller than the keyboard allows for).
  Run: `g++ -std=c++17 -I../.. -o /tmp/wordtext test.cpp && /tmp/wordtext stacks.txt`
- `passwordbox/`: the decision in `passwordbox.h` on where the keyboard stays out (keyboards switched off by the
  program, passwords, PINs) and when it asks again, against stand-ins for a program's text; also checks that everything asked for is given back.
  Run: `cd passwordbox && g++ -std=c++17 -Wall -fsanitize=address,undefined -Istandin -o /tmp/passwordbox test.cpp && /tmp/passwordbox`
- `arm64/check-pe.py`: reads the two Windows on Arm files: machine type, the exported names, and where the Arm64X
  forwarder leads ARM64 programs and, after applying its Arm64X records as Windows does, x64 programs. `build-arm64.sh` runs it.
  Run: `python3 arm64/check-pe.py ../tip.def ../out/RLIRohingyaPhonetic-aarch64.dll ../out/RLIRohingyaPhonetic-arm64x.dll`
