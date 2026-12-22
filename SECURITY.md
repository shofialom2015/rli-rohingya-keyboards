# Security policy

RLI Rohingya Phonetic Keyboard runs inside every program a person types in, so its security matters.

## Design

- Nothing typed is stored or sent. Text is processed in memory only, on the device.
- The Windows, macOS, Linux and Keyman editions contain no network code.
- The Android and iPhone apps send anonymous usage statistics over HTTPS; the iPhone and iPad keyboard itself has no
  network access. The browser and Chromebook editions accept word-list updates only when they carry a valid Ed25519
  signature from a key built into the package, and send nothing while no key is built in.
- The typing engine (`rsk-core`) contains no unsafe code. The thin C interface the system shells call documents
  its safety contract on every function and never lets an internal error reach the host program.
- Installers published on the Releases page are code-signed. No signing key, keystore, password or certificate is
  stored in this repository.

## Reporting a vulnerability

Please do not open a public issue for a security problem. Use GitHub's private vulnerability reporting for this
repository (Security tab > Report a vulnerability). You will receive an answer as soon as possible.

## Supported versions

| Version | Supported |
| --- | --- |
| Computers 2.0.x | Yes |
| Android 1.0 (build 47 and later) | Yes |
| iPhone and iPad 1.0 (build 14 and later) | Yes |
| Browser and Chromebook 1.3.x, Keyman 1.4 | Yes |
