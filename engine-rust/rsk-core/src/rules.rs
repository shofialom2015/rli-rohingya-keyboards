//! The typing rules: which marks are allowed, automatic Sakin, and the
//! standard typing helpers (long dash, three dots).

use crate::chars::*;

/// The kind of box the person is typing in.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Field {
    /// Ordinary writing: message, note, search. Automatic Sakin and the
    /// typing helpers are on.
    Text,
    /// Web address, email address, password or number. Nothing is added or
    /// changed automatically.
    Plain,
}

/// Tone marks allowed on one letter. One for now: phone fonts (Android Noto 2.002) draw two marks
/// on the same point. Set back to 2 when phones get the fixed font (Shofi Alom, 17 Dec 2026).
pub const MAX_TONES: usize = 1;

/// FREE MARKS (Shofi Alom, 17 Dec 2026): until phone fonts and Unicode are settled, every mark
/// (Har Bhai, Tela, Taana, Thossi, Sakin, Nakhon Na) may be placed after any letter of the script,
/// as many as the writer wants, in the order typed, with no limit. Set to false to bring back all the placement rules below.
pub const FREE_MARKS: bool = true;

/// Why a key press was refused.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Block {
    /// A tone mark, Thossi or Sakin right after Nakhon Na.
    AfterNakhonNa,
    /// Anything on the vowel carrier.
    OnCarrier,
    /// A tone mark where there is no vowel (or semivowel Ya, Kinna Ya).
    ToneNeedsVowel,
    /// The same tone mark twice on one vowel.
    ToneRepeated,
    /// A third mark on one vowel.
    ToneTooMany,
    /// Thossi where there is no consonant.
    ThossiNeedsConsonant,
    /// A second Thossi on the same letter.
    ThossiRepeated,
    /// Sakin where there is no consonant.
    SakinNeedsConsonant,
    /// Sakin after a letter that never takes it. Holds that letter.
    NoSakinAfter(char),
    /// Sakin after a letter that already has a mark.
    SakinAfterMark,
}

impl Block {
    /// The short English message shown to the person.
    pub fn message(self) -> String {
        match self {
            Block::AfterNakhonNa => "No mark is permitted after Nakhon Na.".into(),
            Block::OnCarrier => "No mark is placed on the vowel carrier.".into(),
            Block::ToneNeedsVowel => "Tone marks are placed on a vowel. Enter the vowel first.".into(),
            Block::ToneRepeated => "This tone mark is already on the vowel.".into(),
            Block::ToneTooMany => "No more marks can be placed on this letter.".into(),
            Block::ThossiNeedsConsonant => "Thossi is placed on a consonant only.".into(),
            Block::ThossiRepeated => "Thossi is already on this consonant.".into(),
            Block::SakinNeedsConsonant => "Sakin is placed after a consonant only.".into(),
            Block::NoSakinAfter(c) => format!("{} does not take Sakin.", name(c)),
            Block::SakinAfterMark => "Sakin is placed directly after the consonant.".into(),
        }
    }
}

/// What the host must do to the text before the cursor.
#[derive(Clone, Debug, PartialEq, Eq, Default)]
pub struct Edit {
    /// Number of characters (Unicode scalar values) to remove before the cursor.
    pub delete: usize,
    /// Text to insert at the cursor after removing.
    pub insert: String,
    /// Set when the key (or part of it) was refused by a rule.
    pub blocked: Option<Block>,
    /// True when a Sakin was added automatically. The host may offer Undo.
    pub sakin_added: bool,
}

fn last_base(a: &[char]) -> Option<usize> {
    a.iter().rposition(|&c| !is_combining(c))
}

/// Checks one character against the rules. `before` is the text before the
/// cursor. Returns `None` when the character may be typed.
pub fn why(before: &[char], ch: char) -> Option<Block> {
    let j = last_base(before);
    let base = j.map(|j| before[j]);
    let marks: &[char] = match j {
        Some(j) => &before[j + 1..],
        None => before,
    };
    let last = before.last().copied();
    if ch == SAKIN {
        // The only restriction (Sakin key rule):
        // the Sakin key types only right after one of the 15 Sakin letters, with or without a Thossi
        // in between. After anything else (the 13 letters, a vowel, a digit, a space, the start of a
        // line, another Sakin) it types nothing. Thossi is looked past (also when pressed twice),
        // exactly as the automatic Sakin does, so both always agree.
        let mut k = before.len();
        while k > 0 && before[k - 1] == THOSSI {
            k -= 1;
        }
        return match k.checked_sub(1).map(|i| before[i]) {
            Some(b) if takes_sakin(b) => None,
            Some(b) if is_consonant(b) || b == CARRIER => Some(Block::NoSakinAfter(b)),
            _ => Some(Block::SakinNeedsConsonant),
        };
    }
    if FREE_MARKS {
        // No other limitations (Shofi Alom, 17 Dec 2026): every other mark is typed exactly as pressed.
        return None;
    }
    if last == Some(NAKHON_NA) && (ch == THOSSI || ch == SAKIN) {
        return Some(Block::AfterNakhonNa);
    }
    if ch == NAKHON_NA && last == Some(CARRIER) {
        return Some(Block::OnCarrier);
    }
    if is_tone(ch) {
        match base {
            Some(b) if takes_tone(b) => {}
            _ => return Some(Block::ToneNeedsVowel),
        }
        if marks.contains(&THOSSI) {
            // Ya with Thossi is a doubled consonant, not a semivowel.
            return Some(Block::ToneNeedsVowel);
        }
        if marks.contains(&ch) {
            return Some(Block::ToneRepeated);
        }
        if marks.len() >= MAX_TONES {
            return Some(Block::ToneTooMany);
        }
    } else if ch == THOSSI {
        match base {
            Some(b) if takes_thossi(b) => {}
            _ => return Some(Block::ThossiNeedsConsonant),
        }
        if marks.contains(&THOSSI) {
            return Some(Block::ThossiRepeated);
        }
        if marks.iter().any(|&m| is_tone(m)) {
            // Ya with a tone mark is a semivowel, not a doubled consonant.
            return Some(Block::ThossiNeedsConsonant);
        }
    } else if ch == SAKIN {
        let b = match base {
            Some(b) if is_consonant(b) => b,
            _ => return Some(Block::SakinNeedsConsonant),
        };
        if !takes_sakin(b) {
            return Some(Block::NoSakinAfter(b));
        }
        if !marks.is_empty() {
            return Some(Block::SakinAfterMark);
        }
    }
    None
}

fn auto_sakin(a: &mut Vec<char>, field: Field) -> bool {
    if field != Field::Text {
        return false;
    }
    if let Some(j) = last_base(a) {
        // A letter that carries a tone mark is in vowel use: no Sakin.
        if is_consonant(a[j]) && takes_sakin(a[j]) && a.last() != Some(&SAKIN) && !a[j + 1..].iter().any(|&m| is_tone(m)) {
            a.push(SAKIN);
            return true;
        }
    }
    false
}

fn diff(before: &[char], after: &[char], blocked: Option<Block>, sakin_added: bool) -> Edit {
    let common = before
        .iter()
        .zip(after.iter())
        .take_while(|(x, y)| x == y)
        .count();
    Edit {
        delete: before.len() - common,
        insert: after[common..].iter().collect(),
        blocked,
        sakin_added,
    }
}

/// Types `input` (one key, or one choice of a hold menu) after `before`.
///
/// `before` is the text before the cursor. Only its end matters, so the host
/// may pass the last 60 characters or so.
pub fn put(before: &str, input: &str, field: Field) -> Edit {
    let orig: Vec<char> = before.chars().collect();
    let mut a = orig.clone();
    let n = a.len();
    let l1 = a.last().copied();
    let l2 = if n >= 2 { Some(a[n - 2]) } else { None };
    let text = field == Field::Text;

    if text && input == "-" && l1 == Some('-') {
        a[n - 1] = '\u{2014}';
        return diff(&orig, &a, None, false);
    }
    if text && input == "." && l1 == Some('.') && l2 == Some('.') {
        a.truncate(n - 2);
        a.push('\u{2026}');
        return diff(&orig, &a, None, false);
    }
    // No automatic full stop: a double space types two spaces (Institute rule, 17 December 2026).
    let mut sakin_added = false;
    let mut it = input.chars();
    if let (Some(c), None) = (it.next(), it.next()) {
        if is_separator(c) {
            sakin_added = auto_sakin(&mut a, field);
        }
    }
    for ch in input.chars() {
        if let Some(b) = why(&a, ch) {
            return diff(&orig, &a, Some(b), sakin_added);
        }
        // Taana is always written as the second tone mark, so it is drawn on top
        // (Shofi Alom, 17 Dec 2026). A tone mark typed after Taana goes before it.
        if !FREE_MARKS && is_tone(ch) && ch != TAANA && a.last() == Some(&TAANA) {
            let at = a.len() - 1;
            a.insert(at, ch);
        } else {
            a.push(ch);
        }
    }
    diff(&orig, &a, None, sakin_added)
}

fn is_emoji_base(c: char) -> bool {
    let u = c as u32;
    (0x1F000..=0x1FAFF).contains(&u)
        || (0x2600..=0x27BF).contains(&u)
        || (0x2B00..=0x2BFF).contains(&u)
        || (0x2190..=0x21FF).contains(&u)
        || (0x2300..=0x23FF).contains(&u)
        || matches!(u, 0xA9 | 0xAE | 0x203C | 0x2049 | 0x2122 | 0x2139 | 0x3030 | 0x303D | 0x3297 | 0x3299)
}
fn is_regional(c: char) -> bool {
    (0x1F1E6..=0x1F1FF).contains(&(c as u32))
}
fn is_emoji_tail(c: char) -> bool {
    let u = c as u32;
    u == 0xFE0F || u == 0x20E3 || (0x1F3FB..=0x1F3FF).contains(&u)
}

/// How many characters the Delete key removes before the cursor.
///
/// One letter or one mark at a time, so a wrong mark can be removed without
/// losing the letter. A whole emoji (flag, skin tone, joined emoji) is
/// removed in one press.
pub fn delete_len(before: &str) -> usize {
    let a: Vec<char> = before.chars().collect();
    let n = a.len();
    if n == 0 {
        return 0;
    }
    let last = a[n - 1];
    if !(is_emoji_base(last) || is_emoji_tail(last)) {
        return 1;
    }
    if is_regional(last) {
        let run = a.iter().rev().take_while(|&&c| is_regional(c)).count();
        return if run % 2 == 0 { 2 } else { 1 };
    }
    let mut i = n;
    loop {
        while i > 0 && is_emoji_tail(a[i - 1]) {
            i -= 1;
        }
        if i > 0 && (is_emoji_base(a[i - 1]) || a[i - 1].is_ascii_digit() || a[i - 1] == '#' || a[i - 1] == '*') {
            i -= 1;
        } else {
            break;
        }
        if i > 0 && a[i - 1] == '\u{200D}' {
            i -= 1;
        } else {
            break;
        }
    }
    (n - i).max(1)
}
