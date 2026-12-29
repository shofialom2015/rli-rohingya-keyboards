//! The name entries of the shared word list (word-list-shared/BUILD-NOTES.md, 21 Dec 2026).
use rsk_core::Suggester;

fn line(n: usize) -> &'static str { rsk_core::suggest::BUILT_IN_WORDS.lines().nth(n - 1).unwrap() }

#[test]
fn name_suggestions() {
    let sg = Suggester::built_in();
    assert_eq!(sg.len(), 5563);
    let full = line(157);
    let first = line(158);
    let second = full.split(' ').nth(1).unwrap();
    assert_eq!(full.split(' ').next().unwrap(), first);
    let top = |t: &str| sg.suggest(t, 3);
    let f: Vec<char> = first.chars().collect();
    let s2: Vec<char> = second.chars().collect();
    let p = |v: &[char], n: usize| v[..n].iter().collect::<String>();
    assert_eq!(top(&p(&f, 2))[2], full, "two letters: full name third");
    assert_eq!(&top(&p(&f, 3))[..2], &[full, first], "three letters: full name, then first name");
    assert_eq!(top(first)[0], full, "first name typed: full name");
    assert_eq!(top(&p(&s2, s2.len() - 1))[1], second, "second name second");
    println!("NAMES OK: {full}");
}
