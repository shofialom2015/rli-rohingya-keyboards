//! Cursor steps. The cursor never stops between a letter and its marks,
//! its Sakin or its Nakhon Na.

use crate::chars::*;

fn sticks_to_previous(c: char) -> bool {
    is_combining(c)
        || c == SAKIN
        || c == NAKHON_NA
        || matches!(c as u32, 0xFE0F | 0x200D | 0x20E3 | 0x1F3FB..=0x1F3FF)
        || matches!(c as u32, 0x0300..=0x036F | 0x064B..=0x065F | 0x0670)
}

/// Every place the cursor may stand in `text`, counted in characters from
/// the start. Always holds 0 and the length of the text.
pub fn boundaries(text: &str) -> Vec<usize> {
    let a: Vec<char> = text.chars().collect();
    let mut out = vec![0];
    let is_ri = |c: char| (0x1F1E6..=0x1F1FF).contains(&(c as u32));
    // Length of the run of flag letters (regional indicators) that ends just before position i.
    // Kept as a running count so long text costs one pass instead of n squared steps.
    let mut ri_run = if !a.is_empty() && is_ri(a[0]) { 1 } else { 0 };
    let mut i = 1;
    while i < a.len() {
        let after_zwj = a[i - 1] == '\u{200D}';
        let flag_pair = is_ri(a[i]) && ri_run % 2 == 1;
        ri_run = if is_ri(a[i]) { ri_run + 1 } else { 0 };
        if !(sticks_to_previous(a[i]) || after_zwj || flag_pair) {
            out.push(i);
        }
        i += 1;
    }
    if !a.is_empty() {
        out.push(a.len());
    }
    out
}

/// Characters to step back from the cursor to the previous allowed place.
pub fn step_back(before: &str) -> usize {
    let n = before.chars().count();
    let b = boundaries(before);
    if b.len() < 2 {
        return 0;
    }
    n - b[b.len() - 2]
}

/// Characters to step forward from the cursor to the next allowed place.
pub fn step_forward(after: &str) -> usize {
    let b = boundaries(after);
    if b.len() < 2 {
        return 0;
    }
    b[1]
}
