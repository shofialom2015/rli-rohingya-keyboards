//! Random stress test (run with: FUZZ_SECS=600 cargo test --release --test fuzz_rules -- --ignored).
//! Random key sequences; checks after every key: no panic, no U+200E/U+200F ever produced,
//! every AUTOMATIC Sakin stands right after a Sakin letter (the Sakin key itself is free),
//! (any number of Thossi between).
use rsk_core::{delete_len, put, Field};
const TAKES: [u32; 15] = [
    0x10D01, 0x10D02, 0x10D03, 0x10D04, 0x10D07, 0x10D08, 0x10D09, 0x10D0A, 0x10D0F, 0x10D10, 0x10D12, 0x10D13,
    0x10D16, 0x10D17, 0x10D19,
];
fn ok_sakin(t: &[char], i: usize, auto: bool) -> bool {
    let mut j = i;
    let _ = auto;
    while j > 0 && t[j - 1] == '\u{10D27}' {
        j -= 1;
    } // any number of Thossi between
    j > 0 && TAKES.contains(&(t[j - 1] as u32))
}
#[test]
#[ignore]
fn fuzz() {
    let secs: u64 = std::env::var("FUZZ_SECS").ok().and_then(|s| s.parse().ok()).unwrap_or(10);
    let end = std::time::Instant::now() + std::time::Duration::from_secs(secs);
    let mut keys: Vec<String> = (0x10D00..=0x10D39).filter_map(char::from_u32).map(|c| c.to_string()).collect();
    for s in [
        " ",
        "\n",
        "a",
        "Z",
        "1",
        ".",
        ",",
        "?",
        "\u{060C}",
        "\u{06D4}",
        "\u{061F}",
        "(",
        ")",
        "-",
        "\u{2014}",
        "😀",
        "👍🏽",
        "\u{200F}",
        "\u{200E}",
        "\u{10D01}\u{10D27}",
        "\u{10D19}\u{10D25}",
    ] {
        keys.push(s.into());
    }
    let mut seed: u64 = 0x2026_1219;
    let mut rnd = || {
        seed ^= seed << 13;
        seed ^= seed >> 7;
        seed ^= seed << 17;
        seed
    };
    let (mut n, mut runs) = (0u64, 0u64);
    while std::time::Instant::now() < end {
        runs += 1;
        let mut t: Vec<char> = Vec::new();
        let field = if rnd() % 4 == 0 { Field::Plain } else { Field::Text };
        for _ in 0..60 {
            let before: String = t.iter().collect();
            if rnd() % 10 == 0 {
                let d = delete_len(&before).min(t.len());
                t.truncate(t.len() - d);
                continue;
            }
            let k = &keys[(rnd() % keys.len() as u64) as usize];
            let e = put(&before, k, field);
            assert!(e.delete <= t.len());
            let typed_marks = k.contains('\u{200F}') || k.contains('\u{200E}');
            assert!(
                typed_marks || (!e.insert.contains('\u{200F}') && !e.insert.contains('\u{200E}')),
                "{before:?}+{k:?}"
            );
            let keep = t.len() - e.delete;
            t.truncate(keep);
            let start = t.len();
            t.extend(e.insert.chars());
            for i in start..t.len() {
                if t[i] == '\u{10D22}' && !k.contains('\u{10D22}') {
                    assert!(
                        ok_sakin(&t, i, true),
                        "bad Sakin: {before:?} + {k:?} -> {:?}",
                        t.iter().collect::<String>()
                    );
                }
            }
            n += 1;
        }
    }
    println!("FUZZ OK: {runs} runs, {n} keys, {secs} s");
}
