//! The key layout: one definition for every phone.
//!
//! Four rows. RLI Rohingya Phonetic: the letters sit in the same places as on the RLI computer layout.
//! Marks are on the Shift page and in the hold menus.

use crate::chars::*;

/// The three letter rows, in the order the keys appear from left to right.
/// US English key sizes (10, 9, 7 keys), the same places as the RLI Rohingya Phonetic computer layout.
pub const LETTERS: [&[char]; 3] = [
    &[
        '\u{10D1B}',
        '\u{10D16}',
        '\u{10D20}',
        '\u{10D0C}',
        '\u{10D03}',
        '\u{10D18}',
        '\u{10D1F}',
        '\u{10D1E}',
        '\u{10D21}',
        '\u{10D02}',
    ],
    &[
        '\u{10D1D}',
        '\u{10D0F}',
        '\u{10D0A}',
        '\u{10D09}',
        '\u{10D12}',
        '\u{10D07}',
        '\u{10D05}',
        '\u{10D11}',
        '\u{10D13}',
    ],
    &['\u{10D0E}', '\u{10D10}', '\u{10D06}', '\u{10D00}', '\u{10D01}', '\u{10D15}', '\u{10D14}'],
];

const PUNCT_ROW: &[char] = &[FULL_STOP, COMMA, QUESTION, '!', '\''];
const MID_ROW: &[char] = &['-', '/', ':', SEMICOLON, '(', ')', '$', '&', '@', '"'];

/// The Shift page: the second character of each letter key, as on the computer's Shift layer (RLI Rohingya Phonetic
/// layout 1.0, frozen 19 Dec 2026). Keys with no second character are BLANK. The punctuation lives on the numbers page.
pub const SHIFT: [&[char]; 3] = [
    &[SAKIN, '\u{10D17}', TELA, '\u{10D0D}', '\u{10D04}', '\u{10D19}', BLANK, BLANK, BLANK, BLANK],
    &[TAANA, BLANK, '\u{10D0B}', BLANK, '\u{10D1A}', HAR_BHAI, BLANK, '\u{10D08}', BLANK],
    &[BLANK, BLANK, BLANK, THOSSI, BLANK, NAKHON_NA, BLANK],
];

/// A Shift key with no second character: it shows nothing and types nothing.
pub const BLANK: char = '\0';

/// The numbers page: Rohingya digits 1 to 9 then 0.
pub const NUMBERS: [&[char]; 3] = [
    &[
        '\u{10D31}',
        '\u{10D32}',
        '\u{10D33}',
        '\u{10D34}',
        '\u{10D35}',
        '\u{10D36}',
        '\u{10D37}',
        '\u{10D38}',
        '\u{10D39}',
        '\u{10D30}',
    ],
    MID_ROW,
    PUNCT_ROW,
];

/// The symbols page.
pub const SYMBOLS: [&[char]; 3] = [
    &['[', ']', '{', '}', '#', '%', '^', '*', '+', '='],
    &['_', '\\', '|', '~', '<', '>', '\u{20AC}', '\u{00A3}', '\u{00A5}', '\u{2022}'],
    PUNCT_ROW,
];

/// The choices shown when a key is held. Never repeats the key itself.
/// The vowel carrier has no menu, because nothing may sit on it.
pub fn hold(key: char) -> Vec<String> {
    let s = |v: &[char]| v.iter().collect::<String>();
    match key {
        CARRIER => vec![],
        '\u{10D16}' => vec![s(&['\u{10D17}']), s(&[key, THOSSI])],
        '\u{10D18}' => vec![
            s(&['\u{10D19}']),
            s(&['\u{10D19}', TELA]),
            s(&['\u{10D19}', HAR_BHAI]),
            s(&['\u{10D19}', TAANA]),
            s(&[key, THOSSI]),
        ],
        '\u{10D15}' => vec![s(&[NAKHON_NA]), s(&[key, THOSSI])],
        // The second letter of a key, the same as Shift on that key (layout 1.0).
        '\u{10D0C}' => vec![s(&['\u{10D0D}']), s(&[key, THOSSI])],
        '\u{10D03}' => vec![s(&['\u{10D04}']), s(&[key, THOSSI])],
        '\u{10D0A}' => vec![s(&['\u{10D0B}']), s(&[key, THOSSI])],
        '\u{10D12}' => vec![s(&['\u{10D1A}']), s(&[key, THOSSI])],
        '\u{10D11}' => vec![s(&['\u{10D08}']), s(&[key, THOSSI])],
        c if is_vowel(c) => vec![s(&[c, TELA]), s(&[c, HAR_BHAI]), s(&[c, TAANA])],
        c if is_consonant(c) => vec![s(&[c, THOSSI])],
        FULL_STOP => vec![".".into()],
        COMMA => vec![",".into()],
        QUESTION => vec!["?".into()],
        SEMICOLON => vec![";".into()],
        '-' => vec!["\u{2014}".into()], // no Tatweel (layout 1.0)
        c if ('\u{10D30}'..='\u{10D39}').contains(&c) => {
            vec![(((c as u32 - 0x10D30) as u8 + b'0') as char).to_string()]
        }
        _ => vec![],
    }
}

/// Every character the layout can type on its Rohingya pages.
pub fn all_keys() -> Vec<char> {
    let mut v: Vec<char> = Vec::new();
    for page in [&LETTERS[..], &SHIFT[..], &NUMBERS[..], &SYMBOLS[..]] {
        for row in page {
            for &c in *row {
                if c != BLANK && !v.contains(&c) {
                    v.push(c);
                }
            }
        }
    }
    v
}
