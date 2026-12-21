//! Robustness test: random key sequences, random text and hostile input must
//! never make the engine panic, and every answer must stay inside the text.
//! The engine runs inside the keyboard process, so a panic would close the keyboard.
use rsk_core::{cursor, delete_len, layout, put, Field, Suggester};

struct Rng(u64);
impl Rng {
    fn next(&mut self) -> u64 {
        self.0 ^= self.0 << 13;
        self.0 ^= self.0 >> 7;
        self.0 ^= self.0 << 17;
        self.0
    }
    fn below(&mut self, n: usize) -> usize {
        (self.next() % n as u64) as usize
    }
}

fn pool() -> Vec<String> {
    let mut p: Vec<String> = layout::all_keys().iter().map(|c| c.to_string()).collect();
    for k in layout::all_keys() {
        p.extend(layout::hold(k));
    }
    for s in [
        " ",
        "\n",
        ".",
        ",",
        "-",
        "a",
        "Z",
        "9",
        "\u{10D22}",
        "\u{10D23}",
        "\u{10D24}",
        "\u{10D25}",
        "\u{10D26}",
        "\u{10D27}",
        "😀",
        "👍🏽",
        "👨‍👩‍👧",
        "\u{200D}",
        "\u{FE0F}",
        "\u{0301}",
        "\u{0}",
        "\u{FFFD}",
        "\u{10FFFF}",
        "ا",
        "অ",
        "e\u{301}",
    ] {
        p.push(s.to_string());
    }
    p
}

#[test]
fn random_sequences_never_panic() {
    let sg = Suggester::built_in();
    let pool = pool();
    let mut rng = Rng(0x9E37_79B9_7F4A_7C15);
    let mut text = String::new();
    let mut ops = 0u64;
    for _ in 0..200_000 {
        let field = if rng.below(4) == 0 { Field::Plain } else { Field::Text };
        match rng.below(10) {
            0 => {
                let n = delete_len(&text);
                let len = text.chars().count();
                assert!(n <= len, "delete_len {n} > {len}");
                if len > 0 {
                    assert!(n >= 1, "delete removes nothing from {:?}", text);
                }
                let keep = len - n;
                text = text.chars().take(keep).collect();
            }
            1 => {
                let b = cursor::step_back(&text);
                assert!(b <= text.chars().count());
                let f = cursor::step_forward(&text);
                assert!(f <= text.chars().count());
                let _ = cursor::boundaries(&text);
            }
            2 => {
                let v = sg.suggest(&text, 8);
                assert!(v.len() <= 8);
                let _ = Suggester::current_word(&text);
            }
            3 => {
                text.clear();
            }
            4 => {
                // long random junk, as another application may hand over
                for _ in 0..rng.below(80) {
                    text.push(char::from_u32(rng.next() as u32 % 0x11_0000).unwrap_or('x'));
                }
            }
            _ => {
                let input = &pool[rng.below(pool.len())];
                let e = put(&text, input, field);
                let len = text.chars().count();
                assert!(e.delete <= len, "edit deletes {} of {}", e.delete, len);
                assert!(e.insert.chars().count() <= 8, "insert too long {:?}", e.insert);
                if e.blocked.is_some() {
                    assert!(e.delete == 0 && e.insert.is_empty(), "blocked edit changes text");
                }
                let keep = len - e.delete;
                text = text.chars().take(keep).chain(e.insert.chars()).collect();
            }
        }
        if text.chars().count() > 400 {
            text = text.chars().rev().take(120).collect::<Vec<_>>().into_iter().rev().collect();
        }
        ops += 1;
    }
    eprintln!("{ops} random operations, no panic");
}

#[test]
fn rules_hold_for_every_typed_result() {
    // From empty text, typing only keyboard keys can never produce a forbidden sequence.
    use rsk_core::chars::*;
    let pool: Vec<String> = {
        let mut p: Vec<String> = layout::all_keys().iter().map(|c| c.to_string()).collect();
        for k in layout::all_keys() {
            p.extend(layout::hold(k));
        }
        p.push(" ".into());
        p
    };
    let mut rng = Rng(42);
    let mut text = String::new();
    let tones = [TELA, HAR_BHAI, TAANA];
    for _ in 0..300_000 {
        let e = put(&text, &pool[rng.below(pool.len())], Field::Text);
        let keep = text.chars().count() - e.delete;
        text = text.chars().take(keep).chain(e.insert.chars()).collect();
        let v: Vec<char> = text.chars().collect();
        if rsk_core::rules::FREE_MARKS {
            // No limitations: the text is exactly what was typed; only check it stays valid UTF-8 text of keys.
            assert!(v.iter().all(|c| !c.is_control() || *c == '\n'));
            if text.chars().count() > 300 {
                text.clear();
            }
            continue;
        }
        for i in 1..v.len() {
            let c = v[i];
            let p = v[i - 1];
            if tones.contains(&c) {
                assert!(takes_tone(p) || tones.contains(&p), "tone after {:?} in {:?}", p, text);
                assert_ne!(p, c, "repeated tone");
                if i >= 2 && tones.contains(&p) {
                    assert!(takes_tone(v[i - 2]), "two tones on {:?} in {:?}", v[i - 2], text);
                }
            }
            if c == THOSSI {
                assert!(takes_thossi(p), "Thossi after {:?}", p);
                if i + 1 < v.len() {
                    assert!(!tones.contains(&v[i + 1]), "tone after Thossi in {:?}", text);
                }
            }
            if c == SAKIN {
                let base = if p == THOSSI && i >= 2 { v[i - 2] } else { p };
                assert!(is_consonant(base) && takes_sakin(base), "Sakin after {:?} in {:?}", p, text);
            }
        }
        if text.chars().count() > 300 {
            text.clear();
        }
    }
}
