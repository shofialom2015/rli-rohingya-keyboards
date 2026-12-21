use rsk_core::rules::{put, Field};
fn run(keys: &[&str]) -> (String, String) {
    let mut t = String::new();
    let mut msg = String::new();
    for k in keys {
        let e = put(&t, k, Field::Text);
        let mut c: Vec<char> = t.chars().collect();
        c.truncate(c.len() - e.delete);
        t = c.into_iter().collect::<String>() + &e.insert;
        if let Some(b) = e.blocked {
            msg = b.message();
        }
    }
    (t, msg)
}
fn main() {
    let (ra, u, a, ka, ba, ya, dha, za, na, car, ga, ha, nga, kya) = (
        "\u{10D0C}",
        "\u{10D1F}",
        "\u{10D1D}",
        "\u{10D11}",
        "\u{10D01}",
        "\u{10D18}",
        "\u{10D0A}",
        "\u{10D0E}",
        "\u{10D15}",
        "\u{10D00}",
        "\u{10D12}",
        "\u{10D07}",
        "\u{10D1A}",
        "\u{10D19}",
    );
    let (sak, nn, hb, te, ta, th) = ("\u{10D22}", "\u{10D23}", "\u{10D24}", "\u{10D25}", "\u{10D26}", "\u{10D27}");
    let cases: Vec<Vec<&str>> = vec![
        vec![ra, u, te],
        vec![ra, te],
        vec![ka, th],
        vec![ka, th, th],
        vec![ra, a, th],
        vec![ra, a, hb, te],
        vec![ra, a, hb, te, ta],
        vec![ra, a, te, te],
        vec![ra, a, te, ta],
        vec![ba, sak],
        vec![ka, sak],
        vec![car, nn],
        vec![car, a, nn],
        vec![car, a, nn, te],
        vec![ya, a, ta, dha, " "],
        vec![za, u, ba, a, na, " "],
        vec![ra, u, ha, a, te, nga, ga, kya, a],
        vec![car, a, nn, car, ya],
        vec![za, u, ba, a, na, " ", " "],
        vec![car, th],
        vec![car, te],
        vec![car, sak],
        vec![ra, a, sak],
        vec![ka, th, te],
        vec![ka, th, sak],
        vec![ra, a, te, th],
        vec![ra, a, te, sak],
        vec![ba, sak, sak],
        vec![ba, sak, te],
        vec![ba, sak, th],
        vec![ra, a, nn, th],
        vec![ra, a, te, nn],
        vec![ka, nn],
    ];
    for c in cases {
        let (t, m) = run(&c);
        println!("{:?} | {}", t.chars().map(|c| format!("{:X}", c as u32)).collect::<Vec<_>>().join(" "), m);
    }
}
