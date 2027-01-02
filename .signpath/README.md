# SignPath settings (copies)

These are the artifact configurations to paste into the SignPath project once an application is accepted. SignPath uses
the copies saved in its own project settings; these files keep a public record of them.

| File | Slug in SignPath | Signs |
| --- | --- | --- |
| `programs.xml` | `windows-programs` | The program files, with the two for Windows on Arm, and the uninstaller |
| `installer.xml` | `windows-installer` | The finished Setup file |

The NSIS helper files inside Setup (`System.dll`, `nsExec.dll`, `nsDialogs.dll`) are made by the NSIS project, so they
are not signed here. The PowerShell helper `add-language.ps1` passes through unsigned.
