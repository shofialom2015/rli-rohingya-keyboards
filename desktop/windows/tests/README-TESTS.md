# Windows Setup tests that run without Windows

Windows cannot run on the Linux build machine, so the language step is also tested against stand-ins.
They show the logic is right; they do not replace a test on a real PC.

- `addlang-sim/`: compiles the real `addlang.cpp` on Linux with a fake `input.dll` (InstallLayoutOrTip,
  EnumEnabledLayoutOrTip) and fake registry. 16 situations (clean PC, only one string form accepted,
  old "Private use" entry, English refused, everything refused, sign-in marker, remove).
  Run: `cd addlang-sim && g++ -std=c++17 -I. -o t test.cpp && ./t`
- `powershell-mock/test-add-language.ps1`: runs the real `add-language.ps1` in PowerShell 7 with mocked
  Windows language cmdlets, regsvr32 and registry. Cases: clean, stray, old24, second, norhg, had203, mixed,
  noen; modes: (install), user-norereg, user-done, remove.
  Run: `pwsh -File test-add-language.ps1 -Script ../../add-language.ps1 -Case clean [-Mode remove]`
