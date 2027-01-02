//! RLI Rohingya Phonetic for computers (Windows, Mac, Linux).
//!
//! Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute.
//!
//! The standard computer layout ([`keymap`]) on top of the same engine as the
//! phone keyboard (`rsk-core`): automatic Sakin, the long dash, three dots.
//! Each platform shell (Windows TSF, macOS InputMethodKit, Linux IBus) only
//! turns its own key code into a key number, gives the text before the cursor
//! and applies the answer. No file, no network, nothing stored.
#![deny(missing_docs)]

pub mod ffi;
pub mod keymap;

pub use rsk_core::{Edit, Field};

/// Which operating system the key code comes from.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Platform {
    /// Windows virtual-key code.
    Windows,
    /// macOS virtual key code (kVK).
    Mac,
    /// Linux evdev key code.
    Linux,
}

/// Modifier keys held with the key.
#[derive(Clone, Copy, Debug, Default, PartialEq, Eq)]
pub struct Mods {
    /// Shift.
    pub shift: bool,
    /// AltGr (Windows, Linux) or Option (Mac).
    pub altgr: bool,
}

/// What the shell must do with a key press.
#[derive(Clone, Debug, PartialEq, Eq)]
pub enum Outcome {
    /// Not a key of the layout (or Ctrl/Cmd shortcut): give it to the application unchanged.
    PassThrough,
    /// A layout key that types nothing at this level: swallow it.
    Swallow,
    /// Remove `delete` characters before the cursor, then insert `insert`.
    Type(Edit),
}

/// Index of the first number pad key (0) in [`keymap::KEYS`]; the pad keys follow in order 0-9.
pub const FIRST_NUMPAD: usize = keymap::KEY_COUNT - 10;

/// The key number (index into [`keymap::KEYS`]) for a platform key code.
pub fn key_index(p: Platform, code: u32) -> Option<usize> {
    let t: &[u16] = match p {
        Platform::Windows => &keymap::WIN_VK,
        Platform::Mac => &keymap::MAC_KVK,
        Platform::Linux => &keymap::LINUX_EVDEV,
    };
    t.iter().position(|&c| u32::from(c) == code)
}

/// The text a key gives at a level, before the rules.
pub fn output(key: usize, m: Mods) -> Option<&'static str> {
    let k = keymap::KEYS.get(key)?;
    if m.altgr && m.shift {
        k.5
    } else if m.altgr {
        k.4
    } else if m.shift {
        k.3
    } else {
        k.2
    }
}

/// A key press. `before` is the text before the cursor (the last 60 characters are enough).
pub fn press(before: &str, key: usize, m: Mods, field: Field) -> Outcome {
    if key >= keymap::KEY_COUNT {
        return Outcome::PassThrough;
    }
    if key >= FIRST_NUMPAD && m.shift {
        // Shift + number pad keeps its usual job (Home, End, arrows ...).
        return Outcome::PassThrough;
    }
    match output(key, m) {
        None => Outcome::Swallow,
        Some(s) => Outcome::Type(rsk_core::put(before, s, field)),
    }
}

/// Called before Enter or Tab reaches the application: adds the automatic
/// Sakin to the word that ends there. The Enter or Tab itself is not typed
/// by the keyboard, so the application keeps its own behaviour (send, new line, next field).
pub fn end_of_line(before: &str, field: Field) -> Option<Edit> {
    let mut e = rsk_core::put(before, "\n", field);
    if e.insert.ends_with('\n') {
        e.insert.pop();
    }
    if e.delete == 0 && e.insert.is_empty() {
        None
    } else {
        Some(e)
    }
}

/// The built-in word list of the phone keyboard (same file, same order).
fn words() -> &'static rsk_core::Suggester {
    static W: std::sync::OnceLock<rsk_core::Suggester> = std::sync::OnceLock::new();
    W.get_or_init(rsk_core::Suggester::built_in)
}

/// Word suggestions, exactly as on the phone: a sum ending in "=" offers its
/// result ("= 9"); otherwise up to `max` (at most 8) words that complete the
/// word before the cursor, marks ignored when matching. None in password,
/// address and number boxes.
pub fn suggestions(before: &str, max: usize, field: Field) -> Vec<String> {
    if field == Field::Plain {
        return Vec::new();
    }
    if let Some(r) = rsk_core::calc::result(before) {
        return vec![format!("= {}", r)];
    }
    words().suggest(before, max.min(8)).into_iter().map(String::from).collect()
}

/// The edit when a suggestion is chosen, exactly as on the phone: the word
/// being typed is replaced by the chosen word and a space; a sum result is
/// added after the "=" without replacing anything.
pub fn pick(before: &str, choice: &str) -> Edit {
    match choice.strip_prefix("= ") {
        Some(r) => Edit { delete: 0, insert: r.to_string(), ..Default::default() },
        None => Edit {
            delete: rsk_core::Suggester::current_word(before).chars().count(),
            insert: format!("{} ", choice),
            ..Default::default()
        },
    }
}

/// Number of UTF-16 code units in the last `n` characters of `before`
/// (Windows and macOS count text in UTF-16 units).
pub fn utf16_len_of_last(before: &str, n: usize) -> usize {
    before.chars().rev().take(n).map(char::len_utf16).sum()
}

#[cfg(test)]
mod tests {
    use super::*;
    fn ty(before: &str, key: usize, m: Mods) -> String {
        match press(before, key, m, Field::Text) {
            Outcome::Type(e) => {
                let mut s: Vec<char> = before.chars().collect();
                s.truncate(s.len() - e.delete);
                s.into_iter().collect::<String>() + &e.insert
            }
            o => panic!("{:?}", o),
        }
    }
    const N: Mods = Mods { shift: false, altgr: false };
    const S: Mods = Mods { shift: true, altgr: false };
    fn k(id: &str) -> usize {
        keymap::KEYS.iter().position(|x| x.0 == id).unwrap()
    }
    #[test]
    fn layout_matches_frozen_layout() {
        // Every key of the frozen layout (layoutD.json), plain and Shift.
        let want: &[(&str, Option<&str>, Option<&str>)] = &[
            ("OEM_3", None, None),
            ("Q", Some("\u{10D1B}"), None),
            ("W", Some("\u{10D16}"), Some("\u{10D17}")),
            ("E", Some("\u{10D20}"), None),
            ("R", Some("\u{10D0C}"), Some("\u{10D0D}")),
            ("T", Some("\u{10D03}"), Some("\u{10D04}")),
            ("Y", Some("\u{10D18}"), Some("\u{10D19}")),
            ("U", Some("\u{10D1F}"), None),
            ("I", Some("\u{10D1E}"), None),
            ("O", Some("\u{10D21}"), None),
            ("P", Some("\u{10D02}"), None),
            ("OEM_4", Some("]"), Some("}")),
            ("OEM_6", Some("["), Some("{")),
            ("OEM_5", Some("\\"), Some("|")),
            ("A", Some("\u{10D1D}"), Some("\u{10D26}")),
            ("S", Some("\u{10D0F}"), Some("\u{10D22}")),
            ("D", Some("\u{10D0A}"), Some("\u{10D0B}")),
            ("F", Some("\u{10D09}"), Some("\u{10D25}")),
            ("G", Some("\u{10D12}"), Some("\u{10D1A}")),
            ("H", Some("\u{10D07}"), Some("\u{10D24}")),
            ("J", Some("\u{10D05}"), None),
            ("K", Some("\u{10D11}"), Some("\u{10D08}")),
            ("L", Some("\u{10D13}"), None),
            ("OEM_1", Some("\u{61B}"), Some(":")),
            ("OEM_7", Some("'"), Some("\"")),
            ("Z", Some("\u{10D0E}"), None),
            ("X", Some("\u{10D10}"), None),
            ("C", Some("\u{10D06}"), None),
            ("V", Some("\u{10D00}"), Some("\u{10D27}")),
            ("B", Some("\u{10D01}"), None),
            ("N", Some("\u{10D15}"), Some("\u{10D23}")),
            ("M", Some("\u{10D14}"), None),
            ("OEM_COMMA", Some("\u{60C}"), Some(">")),
            ("OEM_PERIOD", Some("\u{6D4}"), Some("<")),
            ("OEM_2", Some("/"), Some("\u{61F}")),
            ("K9", Some("\u{10D39}"), Some(")")),
            ("K0", Some("\u{10D30}"), Some("(")),
        ];
        for (id, p, s) in want {
            let x = keymap::KEYS[k(id)];
            assert_eq!((x.2, x.3), (*p, *s), "key {}", id);
        }
        // AltGr / Option = English (US), never mirrored
        assert_eq!(output(k("OEM_4"), Mods { shift: false, altgr: true }), Some("["));
        assert_eq!(output(k("OEM_3"), Mods { shift: true, altgr: true }), Some("~"));
        // No Va, no Tatweel, no ZWJ/ZWNJ anywhere
        for x in keymap::KEYS.iter() {
            for v in [x.2, x.3].into_iter().flatten() {
                assert!(!v.contains(['\u{10D1C}', '\u{640}', '\u{200C}', '\u{200D}']), "{}", x.0);
            }
        }
    }
    #[test]
    fn number_pad_rohingya_digits() {
        let n7 = key_index(Platform::Windows, 0x67).unwrap();
        assert_eq!(output(n7, N), Some("\u{10D37}"));
        assert_eq!(press("", n7, S, Field::Text), Outcome::PassThrough);
        assert_eq!(output(key_index(Platform::Mac, 92).unwrap(), N), Some("\u{10D39}"));
        assert_eq!(output(key_index(Platform::Linux, 82).unwrap(), N), Some("\u{10D30}"));
    }
    #[test]
    fn shift_blank_types_nothing() {
        assert_eq!(press("", k("U"), S, Field::Text), Outcome::Swallow);
        assert_eq!(press("", k("OEM_3"), N, Field::Text), Outcome::Swallow);
    }
    #[test]
    fn sakin_rule_all_letters() {
        // Forever Sakin rule: 15 letters take it at the end of a word that has a vowel sign, the other 13 never.
        let takes = "\u{10D01}\u{10D02}\u{10D03}\u{10D04}\u{10D07}\u{10D08}\u{10D09}\u{10D0A}\u{10D0F}\u{10D10}\u{10D12}\u{10D13}\u{10D16}\u{10D17}\u{10D19}";
        let never = "\u{10D00}\u{10D05}\u{10D06}\u{10D0B}\u{10D0C}\u{10D0D}\u{10D0E}\u{10D11}\u{10D14}\u{10D15}\u{10D18}\u{10D1A}\u{10D1B}";
        let sp = k("SPACE");
        let stem = "\u{10D01}\u{10D1D}"; // Ba, A
        for c in takes.chars() {
            assert_eq!(ty(&format!("{stem}{c}"), sp, N), format!("{stem}{c}\u{10D22} "), "{:X}", c as u32);
            assert_eq!(ty(&c.to_string(), sp, N), format!("{c} "), "lone {:X}", c as u32);
        }
        for c in never.chars() {
            assert_eq!(ty(&format!("{stem}{c}"), sp, N), format!("{stem}{c} "), "{:X}", c as u32);
        }
        // Full stop and comma end a word too
        assert_eq!(
            ty("\u{10D01}\u{10D1D}\u{10D01}", k("OEM_PERIOD"), N),
            "\u{10D01}\u{10D1D}\u{10D01}\u{10D22}\u{6D4}"
        );
    }
    #[test]
    fn auto_sakin_on_space_and_enter() {
        let ba = key_index(Platform::Linux, 48).unwrap(); // B = Ba
        let sp = key_index(Platform::Linux, 57).unwrap();
        let t = ty("\u{10D01}\u{10D1D}", ba, N);
        assert_eq!(t, "\u{10D01}\u{10D1D}\u{10D01}");
        assert_eq!(ty(&t, sp, N), "\u{10D01}\u{10D1D}\u{10D01}\u{10D22} ");
        assert_eq!(end_of_line(&t, Field::Text).unwrap().insert, "\u{10D22}");
        assert!(end_of_line(&t, Field::Plain).is_none());
    }
    #[test]
    fn levels_and_codes_agree() {
        for p in [Platform::Windows, Platform::Mac, Platform::Linux] {
            let codes: Vec<u32> = (0..keymap::KEY_COUNT)
                .map(|i| match p {
                    Platform::Windows => keymap::WIN_VK[i].into(),
                    Platform::Mac => keymap::MAC_KVK[i].into(),
                    Platform::Linux => keymap::LINUX_EVDEV[i].into(),
                })
                .collect();
            for (i, c) in codes.iter().enumerate() {
                assert_eq!(key_index(p, *c), Some(i), "{:?} code {} not unique", p, c);
            }
        }
        let q = key_index(Platform::Windows, 0x50).unwrap(); // P: no Shift character
        assert_eq!(press("", q, S, Field::Text), Outcome::Swallow);
        assert_eq!(utf16_len_of_last("a\u{10D01}", 1), 2);
        // AltGr / Option: English on its usual key; with Shift the usual shifted character
        let lb = key_index(Platform::Windows, 0xDB).unwrap();
        let ag = Mods { shift: false, altgr: true };
        let ags = Mods { shift: true, altgr: true };
        assert_eq!(output(lb, ag), Some("["));
        assert_eq!(output(lb, ags), Some("{"));
        assert_eq!(output(key_index(Platform::Windows, 0x41).unwrap(), ags), Some("A"));
    }

    #[test]
    fn suggestions_like_the_phone() {
        if rsk_core::suggest::BUILT_IN_WORDS.trim().is_empty() {
            return;
        } // no word list in the public source
        let w = suggestions("\u{10D11}", 3, Field::Text);
        assert!(!w.is_empty() && w.len() <= 3, "{:?}", w);
        let ph = rsk_core::Suggester::built_in();
        let want: Vec<String> = ph.suggest("\u{10D11}", 3).into_iter().map(String::from).collect();
        assert_eq!(w, want);
        assert!(suggestions("\u{10D11}", 3, Field::Plain).is_empty());
        assert!(suggestions("", 3, Field::Text).is_empty());
        let e = pick("x \u{10D11}", &w[0]);
        assert_eq!(e.delete, 1);
        assert_eq!(e.insert, format!("{} ", w[0]));
        let s = suggestions("4+5=", 3, Field::Text);
        assert_eq!(s.len(), 1);
        assert!(s[0].starts_with("= "));
        assert_eq!(pick("4+5=", &s[0]).delete, 0);
    }

    #[test]
    fn founder_name_is_offered_whole() {
        // The one two-word entry of the shared list: the founder's full name. The public source has no word list.
        let Some(full) = rsk_core::suggest::BUILT_IN_WORDS.lines().find(|l| l.contains(' ')) else {
            return;
        };
        let first = full.split(' ').next().unwrap();
        let begin = |n: usize| first.chars().take(n).collect::<String>();
        let s = |b: &str| suggestions(b, 3, Field::Text);
        assert_eq!(s(&begin(2)).get(2).map(String::as_str), Some(full));
        assert_eq!(s(&begin(3))[..2], [full.to_string(), first.to_string()]);
        assert_eq!(s(&begin(4)).first().map(String::as_str), Some(full));
        let e = pick(&format!("x {}", begin(3)), full);
        assert_eq!(e.delete, 3);
        assert_eq!(e.insert, format!("{full} "));
    }
}
