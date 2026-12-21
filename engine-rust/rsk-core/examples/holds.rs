use rsk_core::layout::*;
fn main() {
    for c in all_keys() {
        let h = hold(c);
        if !h.is_empty() {
            println!(
                "{}\t{:04X}\t{}",
                c,
                c as u32,
                h.iter()
                    .map(|s| s.chars().map(|x| format!("{:04X}", x as u32)).collect::<Vec<_>>().join("+"))
                    .collect::<Vec<_>>()
                    .join(" | ")
            );
        }
    }
}
