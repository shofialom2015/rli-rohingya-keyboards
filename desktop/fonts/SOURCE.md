# Fonts

## RLI Sans (Regular): the font for Rohingya Script text

Decision (Shofi Alom, 21 Dec 2026): the keyboards install **RLI Sans**, published by Shofi Alom, Founder of the
Rohingya Language Institute.

- RLI Sans 1.000 is Google's Noto Sans Hanifi Rohingya 2.102 Regular with three corrected drawings: Ma at the end of
  a word without the tail at the end of the tall stroke, and the vowel carrier joined to the letter before it (two
  forms). Za is unchanged. All glyph widths, vertical metrics and units per em are the same as the base font.
- The join is made by the font's `calt` and `rclt` features. They are on by default in Windows, macOS and Linux text
  rendering. Ship the file whole: never subset it without these features.
- RLI Sans 1.001 (approved by Shofi Alom, 22 Dec 2026, for every desktop system) keeps the same letters, joining and
  names, and adds two things for Microsoft Word, which applies neither the `calt`/`rclt` joining nor the font's mark
  positioning to Rohingya Script: the joining forms are also reachable through `rlig`, and every tone mark is drawn
  at its final place over the letter. Other applications show the same result as with 1.000.
- RLI Sans 1.002 (approved by Shofi Alom, 23 Dec 2026, for the Windows, macOS and Linux keyboards) keeps the same
  letters, joining, names, line height and spacing as 1.000, and places tone marks exactly (no rounding) with any
  number of marks on one letter: the mark rules are under the `mark` and `mkmk` features, which Word applies to
  Rohingya Script, instead of drawn copies. Word's screen still shows only marks that fit the line height; printed
  and PDF output show every mark.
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

7b2d2efcd52b64d98e0eb339c03dacb2039b6d0754f504d0d08ec670f29b21bb  fonts/RLISans-Regular.ttf   (1.002; 1.001 was 08c3a592...1bb4, 1.000 was 8ad4c684...b518)
