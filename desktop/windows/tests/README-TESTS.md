# Tests of the Windows keyboard

## On real Windows, on GitHub's machines

`.github/workflows/windows-tests.yml` runs these on fresh Windows machines, on Intel/AMD and on Arm, for every push to a
branch whose name starts with `windows/`, or when it is started by hand. The machines are GitHub's standard ones, which
are free for public projects. The public source has no word list, so these builds hold `test-words.txt`, a few made-up
words, to try the suggestion row; results with the full word list can differ in what the row offers and how wide it is.

| Script | What it does |
| --- | --- |
| `candidate-check.ps1` | Installs, upgrades, types, reads what Windows holds, takes pictures, removes and checks that nothing is left |
| `arabic-first.ps1` | Another right-to-left language in the keyboard list before Setup: the keyboard is listed, reached and types |
| `word-trials.ps1`, `office-trials.ps1` | Real key presses in Microsoft Word, Excel and PowerPoint |
| `libreoffice-trials.ps1`, `libreoffice-helper.py` | Real key presses in LibreOffice Writer, Calc and Impress |
| `ab-probe.ps1` | The same words typed and pasted in the Start menu's search, Settings, text boxes, password boxes and a browser |
| `font-route.ps1`, `locale-probe.ps1` | Which font and direction Windows chooses, and what it knows about the language |
| `own-language/` | Measures only: how Windows and Word can treat Rohingya as its own right-to-left language. The keyboard uses none of it yet |
| `check-install.ps1` | The short install check of `windows-installer.yml`, with the installer as the public source makes it |

Excel and PowerPoint need Microsoft Office, which `word-trials.ps1` downloads from Microsoft for the test. It is not
part of this project.

## Without Windows

Windows cannot run in the build container, so some steps are tested against stand-ins. They show the logic is right;
they do not replace a test on a real PC. `bash run-stand-ins.sh` runs the C++ ones.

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
- `fontcmap/`: tells a font that has Rohingya letters from one that has none (`fontcmap.h`).
  Run: `cd fontcmap && g++ -std=c++17 -I../.. -o /tmp/fontcmap test.cpp && /tmp/fontcmap <font with> <font without>`
- `pending/`: the list of files Windows removes at the next restart (`pending.h`): only this keyboard's own files are
  taken off it. Run: `cd pending && g++ -std=c++17 -I../.. -o /tmp/pending test.cpp && /tmp/pending`
- `arm64/check-pe.py`: reads the two Windows on Arm files: machine type, the exported names, and where the Arm64X
  forwarder leads ARM64 programs and, after applying its Arm64X records as Windows does, x64 programs. `build-arm64.sh` runs it.
  Run: `python3 arm64/check-pe.py ../tip.def ../out/RLIRohingyaPhonetic-aarch64.dll ../out/RLIRohingyaPhonetic-arm64x.dll`
