# Code signing (Windows)

Published releases of Rohingya Phonetic Keyboard for Windows are signed so that Windows shows the publisher's name and the
Microsoft Store accepts the installer. The Microsoft Store requires the installer and every program file inside it to
carry an Authenticode signature from a certificate authority in the Microsoft Trusted Root Program.

No certificate, password or key is stored in this repository. Signing happens on the release machine only.

## What is signed

All files are signed with SHA-256 and an RFC 3161 timestamp, so signatures stay valid after the certificate expires:

| File | Why |
| --- | --- |
| `RLIRohingyaPhonetic-x86_64.dll`, `RLIRohingyaPhonetic-i686.dll` | The keyboard for 64-bit and 32-bit programs |
| `RLIRohingyaPhoneticSettings.exe` | The Settings app |
| `RLIRohingyaPhoneticAddLanguage.exe` | Adds the keyboard to the Windows keyboard list |
| `RLIRohingyaPhonetic-aarch64.dll`, `RLIRohingyaPhonetic-arm64x.dll` | The keyboard for Windows on Arm, when the build holds them |
| `add-language.ps1` | PowerShell helper that Setup runs (signature inside the script) |
| `System.dll`, `nsExec.dll`, `nsDialogs.dll` | NSIS helper files that Setup unpacks and runs |
| `Uninstall.exe` | Signed by NSIS while the installer is built |
| `Rohingya-Phonetic-Keyboard-<version>-Windows-Setup.exe` | The installer |

## Option A: Windows (cloud certificate or USB token)

Works with any code-signing certificate that Windows can see, for example Certum SimplySign (cloud), a USB token, or
SSL.com eSigner CKA.

1. Connect the certificate (for SimplySign: sign in to SimplySign Desktop with the code from the SimplySign phone app).
2. Install the tools: `winget install NSIS.NSIS` and `winget install Microsoft.WindowsSDK.10.0.26100`.
3. Put the unsigned build output in `desktop/windows/out/`, open PowerShell in `desktop/windows` and run:

   ```powershell
   powershell -ExecutionPolicy Bypass -File sign\sign-release.ps1
   ```

   The script picks the one valid code-signing certificate (or pass `-Thumbprint <thumbprint>`), signs every file in
   the table above, verifies each signature and prints the installer's SHA-256.

## Option B: Linux build machine

`RLI_SIGN=<script> bash build.sh` signs every file during the build, with one of:

- `sign/sign-jsign.sh`: cloud signing services through jsign (SSL.com eSigner, Azure Key Vault, Google Cloud KMS,
  AWS KMS) or a USB token. Settings are described at the top of the script.
- `sign/sign-osslsigncode.sh`: a `.pfx` file or a PKCS#11 token. Settings are described at the top of the script.

## Checking a signed installer

On Windows: `signtool verify /pa /v Rohingya-Phonetic-Keyboard-<version>-Windows-Setup.exe`, or right-click the file >
Properties > Digital Signatures. On Linux: `osslsigncode verify -in <file>`. To check the files inside the installer,
unpack it with 7-Zip and verify each `.dll` and `.exe`.
