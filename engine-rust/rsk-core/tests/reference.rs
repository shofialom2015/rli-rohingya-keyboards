//! Compares the engine with the reference design (the keyboard test page),
//! case by case. The cases in js_cases.tsv were recorded from that page.
use rsk_core::{delete_len, put, Field, Suggester};

fn unhex(s: &str) -> String {
    s.split(',').filter(|x| !x.is_empty()).map(|x| char::from_u32(u32::from_str_radix(x, 16).unwrap()).unwrap()).collect()
}

#[test]
fn engine_matches_reference_design() {
    // Suggestions are compared against the list the reference cases were recorded with.
    let sg = Suggester::new(include_str!("reference-words.txt"));
    let (mut n_put, mut n_del, mut n_sug) = (0, 0, 0);
    let path = concat!(env!("CARGO_MANIFEST_DIR"), "/tests/js_cases.tsv");
    let data = std::fs::read_to_string(path).unwrap_or_else(|_| panic!(
        "{path} is missing. The repository keeps it compressed: run `gunzip -k tests/js_cases.tsv.gz` in rsk-core first."));
    for (ln, line) in data.lines().enumerate() {
        let f: Vec<&str> = line.split('\t').collect();
        let before = unhex(f[1]);
        match f[0] {
            "T" | "P" => {
                let field = if f[0] == "T" { Field::Text } else { Field::Plain };
                let e = put(&before, &unhex(f[2]), field);
                let keep = before.chars().count() - e.delete;
                let got: String = before.chars().take(keep).chain(e.insert.chars()).collect();
                assert_eq!(got, unhex(f[3]), "line {} text", ln + 1);
                let msg = f[4];
                if msg == "Sakin added" {
                    assert!(e.sakin_added && e.blocked.is_none(), "line {} sakin", ln + 1);
                } else if msg.is_empty() {
                    assert!(e.blocked.is_none() && !e.sakin_added, "line {} unexpected {:?}", ln + 1, e);
                } else {
                    assert_eq!(e.blocked.map(|b| b.message()).unwrap_or_default(), msg, "line {} message", ln + 1);
                }
                n_put += 1;
            }
            "D" => {
                let keep = before.chars().count() - delete_len(&before);
                let got: String = before.chars().take(keep).collect();
                assert_eq!(got, unhex(f[3]), "line {} delete", ln + 1);
                n_del += 1;
            }
            "S" => {
                let want: Vec<String> = f[3].split(' ').filter(|x| !x.is_empty()).map(unhex).collect();
                let got: Vec<String> = sg.suggest(&before, 8).into_iter().map(String::from).collect();
                assert_eq!(got, want, "line {} suggestions", ln + 1);
                n_sug += 1;
            }
            _ => panic!("bad line {}", ln + 1),
        }
    }
    assert!(n_put > 100_000 && n_del > 5_000 && n_sug > 10_000, "{n_put} {n_del} {n_sug}");
    eprintln!("checked {n_put} key presses, {n_del} deletes, {n_sug} suggestion lists");
}
