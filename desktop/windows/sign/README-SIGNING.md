# Signing Rohingya Phonetic Keyboard for Windows

Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute.

Signing is what removes the blue "Windows protected your PC" screen and shows the name on the certificate (**Shofi Alom**) as the
publisher instead of "Unknown publisher". Checked on Microsoft's pages on
19 Dec 2026 (learn.microsoft.com/windows/apps/package-and-deploy/smartscreen-reputation and code-signing-options):

- Installed from the **Microsoft Store**: no SmartScreen screen at all.
- Downloaded from a website: signed files can still show the screen for the first downloads, until Microsoft has
  seen enough safe installs ("reputation"). Signing every release with the same certificate builds it up.
- EV certificates no longer skip the screen (since 2024). Azure Artifact Signing is not accepted by the Store.
- So the one certificate to buy, from a CA in the Microsoft Trusted Root Program (SSL.com, DigiCert, Sectigo ...):
  **now, as a person: an IV (Individual Validated) code-signing certificate** in Shofi Alom's name, for example
  SSL.com with eSigner cloud signing (no USB token needed). The publisher shown is the
  certificate holder, so it matches the publisher in Setup ("Shofi Alom"). The key always stays on a USB token or in the CA's cloud service (a rule since 2023).

## What is signed
Both keyboard files (64-bit and 32-bit), the Settings app, the NSIS helper files Setup unpacks and runs (System, nsExec, nsDialogs), the uninstaller and Setup.exe: SHA-256, with an
RFC 3161 timestamp (so the signatures stay valid after the certificate's year ends).

## Way 0: Certum SimplySign (cloud), the certificate chosen on 20 Dec 2026
Shofi chose Certum's **Open Source Code Signing** certificate (in his name, shown as "Open Source Developer Shofi
Alom"); Certum issues it only for a public open-source project. The key stays in Certum's cloud.
1. Install **SimplySign** on the phone and **SimplySign Desktop** on the Windows PC (from certum.eu), sign in, and
   **connect** (the code comes from the phone app). The certificate then appears in Windows.
2. `winget install NSIS.NSIS` and `winget install Microsoft.WindowsSDK.10.0.26100` (for signtool).
3. Unzip the signing kit, open PowerShell in its `windows` folder and run:
   `powershell -ExecutionPolicy Bypass -File sign\sign-release.ps1`
   It finds the one code-signing certificate, signs both keyboard files, the Settings app, the three NSIS helper
   files that Setup runs, the uninstaller and Setup.exe (timestamp http://time.certum.pl), checks every signature
   and prints the Setup's SHA-256 for the Store.

## Way 1: on Windows (USB token, or eSigner CKA)
1. Install the token's driver from the CA, plug the token in.
2. `winget install NSIS.NSIS` and `winget install Microsoft.WindowsSDK.10.0.26100` (for signtool).
3. Unzip the signing kit, open PowerShell in its `windows` folder and run:
   `powershell -ExecutionPolicy Bypass -File sign\sign-release.ps1`
   (add `-Thumbprint <thumbprint>` if more than one certificate is installed).
4. The signed Setup is in `out\`; the script prints its SHA-256 for the Store and winget.

## Way 2: SSL.com eSigner or another cloud signing service (recommended for the IV certificate)
- On Windows: install SSL.com's **eSigner CKA** (Cloud Key Adapter). It makes the cloud certificate appear in
  Windows like a normal one, so Way 1's `sign\sign-release.ps1 -Thumbprint <thumbprint>` works unchanged.
- On the build machine (Linux), with jsign: `RLI_JSIGN_STORETYPE=ESIGNER`, the login in
  `RLI_JSIGN_STOREPASS_FILE` ("username|password"), the certificate ID in `RLI_JSIGN_ALIAS`, the TOTP secret in
  `RLI_JSIGN_KEYPASS_FILE`, then `RLI_SIGN=$PWD/sign/sign-jsign.sh bash build.sh`
  (other services: see the top of `sign/sign-jsign.sh`).

## Way 3: certificate file (.pfx) or PKCS#11 token on Linux
`RLI_PFX=... RLI_PFX_PASS_FILE=... RLI_SIGN=$PWD/sign/sign-osslsigncode.sh bash build.sh`
(see the top of `sign/sign-osslsigncode.sh`).

Passwords, PINs and certificate files are never put in the repository: they stay on the signing machine.

## Tested (19 Dec 2026)
The whole chain was run with a throw-away test certificate: keyboard files, Settings app, uninstaller (inside
makensis) and Setup.exe were signed and the signatures verified. The test build was then thrown away and the
release built again. The timestamp step could not be reached from the build container (no outside network),
so it was skipped only in that test; a real release must always be timestamped.

## Tested again (20 Dec 2026)
Whole chain with a throw-away certificate: all 8 program files inside the Setup plus Setup.exe itself carry a valid
signature (checked by unpacking the Setup). sign-release.ps1 parses cleanly in PowerShell 7; it has not yet run on a
real Windows PC with a real certificate.

## Tested again (22 Dec 2026, version 2.0.9)
Smart App Control (Windows 11) blocks an unsigned Setup outright, with no "Run anyway" button. It accepts a program
that is signed with a certificate from a CA in Microsoft's Trusted Root Program (Certum is one), and it checks every
file Windows loads, not only Setup. So both signing routes now also sign the language helper
(RLIRohingyaPhoneticAddLanguage.exe) and the PowerShell helper (add-language.ps1, Authenticode signature block;
Setup takes the signed copy from out\, the source file stays unchanged). Throw-away certificate run: all 9 files
inside the Setup (2 keyboard DLLs, Settings, AddLanguage, add-language.ps1, Uninstall, 3 NSIS helpers) plus
Setup.exe itself verify. sign-release.ps1 now reads the version from installer.nsi.
