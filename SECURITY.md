# Security policy

RLI Rohingya Phonetic runs inside every program a person types in, so its security matters.

## Design

- No network code: the keyboards never connect to the internet.
- Nothing typed is stored or sent. Text is processed in memory only.
- The Rust engine contains no unsafe code; every call from the system shells is crash-safe.
- Official installers are code-signed before they are distributed.

## Reporting a vulnerability

Please do not open a public issue for a security problem. Use GitHub's private vulnerability reporting for this
repository (Security tab > Report a vulnerability). You will receive an answer as soon as possible.

## Supported versions

| Version | Supported |
| --- | --- |
| 2.0.x | Yes |
