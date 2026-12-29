//! Locked design change 10 (version 7, 21 December 2026): the automatic Sakin is added only in a word that
//! has a vowel sign (A, I, U, E, O). The vowel carrier, Ya and Kinna Ya are not vowel signs.
//! The cases are taken from the locked version 7 reference cases.
use rsk_core::{put, Field};

/// Types `keys` one at a time into an empty text box.
fn typed(keys: &str) -> String {
    let mut text = String::new();
    for key in keys.chars() {
        let e = put(&text, &key.to_string(), Field::Text);
        let keep = text.chars().count() - e.delete;
        text = text.chars().take(keep).chain(e.insert.chars()).collect();
    }
    text
}

#[test]
fn automatic_sakin_needs_a_vowel_sign_in_the_word() {
    let cases = [
        // La typed alone
        ("\u{10D13} ", "\u{10D13} "),
        // word with vowel signs that ends in La
        ("\u{10D00}\u{10D21}\u{10D11}\u{10D27}\u{10D21}\u{10D13} ", "\u{10D00}\u{10D21}\u{10D11}\u{10D27}\u{10D21}\u{10D13}\u{10D22} "),
        // the vowel carrier and Ya are not vowel signs
        ("\u{10D00}\u{10D13} ", "\u{10D00}\u{10D13} "),
        ("\u{10D18}\u{10D13} ", "\u{10D18}\u{10D13} "),
        // consonants only, with Thossi
        ("\u{10D13}\u{10D27} ", "\u{10D13}\u{10D27} "),
        ("\u{10D01}\u{10D1D}\u{10D02}\u{10D27} ", "\u{10D01}\u{10D1D}\u{10D02}\u{10D27}\u{10D22} "),
        // a vowel sign in an earlier word, or on an earlier line, does not count
        ("\u{10D01}\u{10D1D} \u{10D13} ", "\u{10D01}\u{10D1D} \u{10D13} "),
        ("\u{10D01}\u{10D1D}\n\u{10D13} ", "\u{10D01}\u{10D1D}\n\u{10D13} "),
        // the same test at Return and at a word-ending sign
        ("\u{10D13}\n", "\u{10D13}\n"),
        ("\u{10D00}\u{10D21}\u{10D13}\n", "\u{10D00}\u{10D21}\u{10D13}\u{10D22}\n"),
        ("\u{10D13}\u{06D4}", "\u{10D13}\u{06D4}"),
        ("\u{10D00}\u{10D21}\u{10D13}\u{061F}", "\u{10D00}\u{10D21}\u{10D13}\u{10D22}\u{061F}"),
        // a letter that never takes Sakin, in a word with a vowel sign
        ("\u{10D01}\u{10D1D}\u{10D11} ", "\u{10D01}\u{10D1D}\u{10D11} "),
        // a Sakin typed with the Sakin key stays
        ("\u{10D13}\u{10D22} ", "\u{10D13}\u{10D22} "),
    ];
    for (keys, want) in cases {
        assert_eq!(typed(keys), want, "{keys:?}");
    }
}
