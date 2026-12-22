# Fonts

## RLI Sans (Regular): the font for Rohingya Script text

The keyboards install **RLI Sans**, published by Shofi Alom, Founder of the Rohingya Language Institute.

- RLI Sans 1.000 is Google's Noto Sans Hanifi Rohingya 2.102 Regular with three corrected drawings: Ma at the end of
  a word without the tail at the end of the tall stroke, and the vowel carrier joined to the letter before it (two
  forms). Za is unchanged. All glyph widths, vertical metrics and units per em are the same as the base font.
- The join is made by the font's `calt` and `rclt` features. They are on by default in Windows, macOS and Linux text
  rendering. Ship the file whole: never subset it without these features.
- Family name `RLI Sans`, PostScript name `RLISans-Regular`. Regular weight only.
- Licence: SIL Open Font License 1.1 (OFL.txt). Copyright 2022 The Noto Project Authors; modifications copyright
  2026 Shofi Alom. The name "Noto" is not used for the modified font.

## Bold

There is no corrected bold weight yet. No bold font is installed: applications make bold from RLI Sans, as on Android
and iPhone, so bold text keeps the corrected shapes. (Installing Google's Noto Bold alone would leave a family with
only a Bold face, which font fallback could pick for plain text.)

## Earlier fonts

- Noto Sans Hanifi Rohingya Regular and Bold 2.102 (keyboards 2.0.0 to 2.0.8): replaced by RLI Sans; the installers
  remove the copies they installed and leave any other copy alone.
- "Rohingya Keyboard RLI" (2.0.0 test builds): replaced; the installers remove it.

## Fingerprints (SHA-256)

8ad4c684b3198660b4afaaa0561a0cb6591c79e3f2c4508827c7fb9b3ce6b518  fonts/RLISans-Regular.ttf
