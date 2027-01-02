//! Sakin key: it types a Sakin wherever it is pressed, like every other mark.
//! The automatic Sakin is a separate rule: only after the 15 Sakin letters, at the end of a word that has a vowel sign.
use rsk_core::{put, Field};

const SAKIN: &str = "\u{10D22}";
fn typed(before: &str) -> bool {
    let e = put(before, SAKIN, Field::Text);
    if e.insert.is_empty() {
        assert!(e.blocked.is_some());
        false
    } else {
        assert_eq!(e.insert, SAKIN);
        true
    }
}

#[test]
fn after_each_of_the_15_letters() {
    for c in [
        0x10D01, 0x10D02, 0x10D03, 0x10D04, 0x10D07, 0x10D08, 0x10D09, 0x10D0A, 0x10D0F, 0x10D10, 0x10D12, 0x10D13,
        0x10D16, 0x10D17, 0x10D19,
    ] {
        let l = char::from_u32(c).unwrap().to_string();
        assert!(typed(&l), "{c:X}");
        assert!(typed(&format!("{l}\u{10D27}")), "{c:X} + Thossi");
        assert!(typed(&format!("{l}\u{10D27}\u{10D27}")), "{c:X} + Thossi Thossi");
        assert!(typed(&format!("\u{10D00}\u{10D1D}{l}")), "{c:X} in a word");
    }
}

#[test]
fn also_after_the_13_letters_and_anywhere_else() {
    // the 13 letters that never take the AUTOMATIC Sakin (carrier, Ja, Cha, Da, Ra, Rda, Za, Ka, Ma, Na, Ya, Nga, Nya):
    // the Sakin key types after them too
    for c in [
        0x10D00, 0x10D05, 0x10D06, 0x10D0B, 0x10D0C, 0x10D0D, 0x10D0E, 0x10D11, 0x10D14, 0x10D15, 0x10D18, 0x10D1A,
        0x10D1B,
    ] {
        let l = char::from_u32(c).unwrap().to_string();
        assert!(typed(&l), "{c:X}");
        assert!(typed(&format!("{l}\u{10D27}")), "{c:X} + Thossi");
        // ...but the automatic Sakin still never comes after them
        let auto = put(&format!("\u{10D01}\u{10D1D}{l}"), " ", Field::Text);
        assert!(!auto.sakin_added, "{c:X}: no automatic Sakin");
    }
    for v in 0x10D1D..=0x10D21 {
        assert!(typed(&char::from_u32(v).unwrap().to_string()), "vowel {v:X}");
    }
    for d in 0x10D30..=0x10D39 {
        assert!(typed(&char::from_u32(d).unwrap().to_string()), "digit {d:X}");
    }
    for b in [
        "",
        " ",
        "\n",
        "a",
        "\u{10D01}\u{10D22}",
        "\u{10D01} ",
        "\u{10D01}\u{10D25}",
        "\u{10D23}",
        "\u{10D01}\u{10D22}\u{10D27}",
    ] {
        assert!(typed(b), "{b:?}");
    }
}

#[test]
fn automatic_sakin_still_works() {
    let e = put("\u{10D01}\u{10D1D}\u{10D01}", " ", Field::Text);
    assert!(e.sakin_added);
    let e = put("\u{10D01}\u{10D1D}\u{10D01}\u{10D27}", " ", Field::Text);
    assert!(e.sakin_added);
    // no vowel sign in the word: no automatic Sakin
    for b in ["\u{10D01}", "\u{10D01}\u{10D27}"] {
        assert!(!put(b, " ", Field::Text).sakin_added, "{b:?}");
    }
}

#[test]
fn built_in_word_list_is_the_shared_list() {
    // The word list is not part of the public source; the RLI builds add it (data/README.md).
    // When it is present it must be the shared list of 5,563 entries.
    let n = rsk_core::suggest::BUILT_IN_WORDS.lines().filter(|l| !l.trim().is_empty()).count();
    if n == 0 {
        return;
    }
    assert_eq!(n, 5_563);
    for w in rsk_core::suggest::BUILT_IN_WORDS.lines() {
        assert!(!w.contains('\u{10D1C}'), "no Va in the list: {w}");
    }
}
