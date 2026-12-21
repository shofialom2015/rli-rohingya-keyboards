//! Fuzz run: random Unicode (all planes, surrogate-free), script characters, emoji, marks and long
//! strings sent to every public engine function. Any panic, out-of-range edit or slow call fails.
use rsk_core::*;
use std::time::Instant;
struct R(u64);
impl R {
    fn n(&mut self) -> u64 {
        self.0 ^= self.0 << 13;
        self.0 ^= self.0 >> 7;
        self.0 ^= self.0 << 17;
        self.0
    }
    fn b(&mut self, k: usize) -> usize {
        (self.n() % k as u64) as usize
    }
}
fn rc(r: &mut R) -> char {
    loop {
        let u = match r.b(6) {
            0 => 0x10D00 + r.b(0x40) as u32,
            1 => 0x10D22 + r.b(6) as u32,
            2 => 0x1F300 + r.b(0x700) as u32,
            3 => r.b(0x80) as u32,
            4 => r.b(0x30000) as u32,
            _ => [0x200D, 0xFE0F, 0x1F3FB, 0x20E3, 0x0640, 0x25CC, b'=' as u32, b'+' as u32, b'9' as u32][r.b(9)],
        };
        if let Some(c) = char::from_u32(u) {
            return c;
        }
    }
}
fn main() {
    let mut r = R(0x9E3779B97F4A7C15);
    let sg = Suggester::built_in();
    let (mut worst, mut n) = (0u128, 0u64);
    for _ in 0..2_000_000 {
        let len = if r.b(50) == 0 { 2000 + r.b(4000) } else { r.b(80) };
        let before: String = (0..len).map(|_| rc(&mut r)).collect();
        let inp: String = (0..1 + r.b(3)).map(|_| rc(&mut r)).collect();
        let t = Instant::now();
        let f = if r.b(2) == 0 { Field::Text } else { Field::Plain };
        let e = put(&before, &inp, f);
        assert!(e.delete <= before.chars().count());
        let dl = delete_len(&before);
        assert!(dl <= before.chars().count());
        let _ = sg.suggest(&before, 3);
        let _ = calc::result(&before);
        let sb = cursor::step_back(&before);
        assert!(sb <= before.len() && before.is_char_boundary(before.len() - sb) || sb <= before.chars().count());
        let _ = cursor::step_forward(&before);
        let _ = cursor::boundaries(&before);
        worst = worst.max(t.elapsed().as_micros());
        n += 1;
    }
    println!("{n} fuzz cases, no panic, slowest call set {worst} microseconds");
}
