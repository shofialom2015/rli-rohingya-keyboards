//! Code points of the Rohingya Script (Unicode block Hanifi Rohingya) and the
//! permanent letter classes.

/// Vowel carrier.
pub const CARRIER: char = '\u{10D00}';
/// Sakin: no vowel after the consonant, written at the end of a word.
pub const SAKIN: char = '\u{10D22}';
/// Nakhon Na.
pub const NAKHON_NA: char = '\u{10D23}';
/// Har Bhai tone mark.
pub const HAR_BHAI: char = '\u{10D24}';
/// Tela tone mark (rising).
pub const TELA: char = '\u{10D25}';
/// Taana tone mark (falling).
pub const TAANA: char = '\u{10D26}';
/// Thossi (doubles a consonant).
pub const THOSSI: char = '\u{10D27}';
/// Rohingya full stop.
pub const FULL_STOP: char = '\u{06D4}';
/// Rohingya comma.
pub const COMMA: char = '\u{060C}';
/// Rohingya semicolon.
pub const SEMICOLON: char = '\u{061B}';
/// Rohingya question mark.
pub const QUESTION: char = '\u{061F}';

/// The letter Va (U+10D1C). It is not used in Rohingya and is never offered.
pub const VA_NOT_USED: char = '\u{10D1C}';

/// Consonant or vowel carrier (U+10D00 to U+10D1B).
pub fn is_consonant(c: char) -> bool {
    ('\u{10D00}'..='\u{10D1B}').contains(&c)
}

/// One of the five vowels.
pub fn is_vowel(c: char) -> bool {
    ('\u{10D1D}'..='\u{10D21}').contains(&c)
}

/// Letter that carries a tone mark: one of the five vowels, the two
/// semivowels Ya and Kinna Ya, or Nakhon Na (rule of the Institute,
/// 17 December 2026).
pub fn takes_tone(c: char) -> bool {
    is_vowel(c) || c == '\u{10D18}' || c == '\u{10D19}' || c == NAKHON_NA
}

/// Letter that takes Thossi: a consonant other than the vowel carrier,
/// Kinna Wa and Kinna Ya (Kinna Wa and Kinna Ya stand for half sounds and
/// are never doubled). Ya and Wa do take Thossi.
pub fn takes_thossi(c: char) -> bool {
    is_consonant(c) && c != CARRIER && c != '\u{10D17}' && c != '\u{10D19}'
}

/// Tone mark: Har Bhai, Tela or Taana.
pub fn is_tone(c: char) -> bool {
    matches!(c, HAR_BHAI | TELA | TAANA)
}

/// Mark that sits on a letter: a tone mark or Thossi.
pub fn is_combining(c: char) -> bool {
    is_tone(c) || c == THOSSI
}

/// Any character of the script, letters and signs (U+10D00 to U+10D27).
pub fn is_script_letter(c: char) -> bool {
    ('\u{10D00}'..='\u{10D27}').contains(&c)
}

/// Any character of the block, digits included (U+10D00 to U+10D39).
pub fn is_script(c: char) -> bool {
    ('\u{10D00}'..='\u{10D39}').contains(&c)
}

/// Permanent rule: these 15 consonants take Sakin at the end of a word.
/// The vowel carrier and the other 12 consonants never take Sakin.
pub fn takes_sakin(c: char) -> bool {
    matches!(
        c,
        '\u{10D01}' // Ba
        | '\u{10D02}' // Pa
        | '\u{10D03}' // Tha
        | '\u{10D04}' // Ta
        | '\u{10D07}' // Ha
        | '\u{10D08}' // Kha
        | '\u{10D09}' // Fa
        | '\u{10D0A}' // Dha
        | '\u{10D0F}' // Sa
        | '\u{10D10}' // Sha
        | '\u{10D12}' // Ga
        | '\u{10D13}' // La
        | '\u{10D16}' // Wa
        | '\u{10D17}' // Kinna Wa
        | '\u{10D19}' // Kinna Ya
    )
}

/// A character that ends a word. Automatic Sakin is decided when one is typed.
pub fn is_separator(c: char) -> bool {
    matches!(
        c,
        ' ' | '\n' | COMMA | QUESTION | FULL_STOP | SEMICOLON | '.' | '!' | '?' | ':' | ','
    )
}

/// English name of a letter, used in messages such as "Ka does not take Sakin.".
pub fn name(c: char) -> &'static str {
    match c as u32 {
        0x10D00 => "Aa",
        0x10D01 => "Ba",
        0x10D02 => "Pa",
        0x10D03 => "Tha",
        0x10D04 => "Ta",
        0x10D05 => "Ja",
        0x10D06 => "Cha",
        0x10D07 => "Ha",
        0x10D08 => "Kha",
        0x10D09 => "Fa",
        0x10D0A => "Dha",
        0x10D0B => "Da",
        0x10D0C => "Ra",
        0x10D0D => "Rda",
        0x10D0E => "Za",
        0x10D0F => "Sa",
        0x10D10 => "Sha",
        0x10D11 => "Ka",
        0x10D12 => "Ga",
        0x10D13 => "La",
        0x10D14 => "Ma",
        0x10D15 => "Na",
        0x10D16 => "Wa",
        0x10D17 => "Kinna Wa",
        0x10D18 => "Ya",
        0x10D19 => "Kinna Ya",
        0x10D1A => "Nga",
        0x10D1B => "Nya",
        0x10D1D => "A",
        0x10D1E => "I",
        0x10D1F => "U",
        0x10D20 => "E",
        0x10D21 => "O",
        0x10D22 => "Sakin",
        0x10D23 => "Nakhon Na",
        0x10D24 => "Har Bhai",
        0x10D25 => "Tela",
        0x10D26 => "Taana",
        0x10D27 => "Thossi",
        _ => "",
    }
}
