//! Small command line tool to try the engine.
//! Each input line: `put <T|P> <before hex> <input hex>`, `del <before hex>`
//! or `sug <before hex>`. Hex is code points separated by commas.
use rsk_core::{delete_len, put, Field, Suggester};
use std::io::{self, BufRead, Write};

fn unhex(s: &str) -> String {
    s.split(',')
        .filter(|x| !x.is_empty())
        .filter_map(|x| u32::from_str_radix(x, 16).ok())
        .filter_map(char::from_u32)
        .collect()
}
fn hex(s: &str) -> String {
    s.chars().map(|c| format!("{:X}", c as u32)).collect::<Vec<_>>().join(",")
}
fn main() {
    let sg = Suggester::built_in();
    let out = io::stdout();
    let mut out = out.lock();
    for line in io::stdin().lock().lines().map_while(Result::ok) {
        let p: Vec<&str> = line.split(' ').collect();
        let r = match p.as_slice() {
            ["put", f, b, i] => {
                let e = put(&unhex(b), &unhex(i), if *f == "T" { Field::Text } else { Field::Plain });
                format!(
                    "{} {} {} {}",
                    e.delete,
                    hex(&e.insert),
                    e.blocked.map(|b| b.message()).unwrap_or_default().replace(' ', "_"),
                    e.sakin_added as u8
                )
            }
            ["del", b] => delete_len(&unhex(b)).to_string(),
            ["sug", b] => sg.suggest(&unhex(b), 8).iter().map(|w| hex(w)).collect::<Vec<_>>().join(" "),
            _ => "?".into(),
        };
        let _ = writeln!(out, "{r}");
    }
}
