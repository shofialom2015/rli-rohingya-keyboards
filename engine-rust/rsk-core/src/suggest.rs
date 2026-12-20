//! Word suggestions from a word list that is inside the app.
//!
//! Matching ignores marks: the person may type the letters without tone
//! marks, Thossi or Sakin and still be offered the full spelling.

use crate::chars::*;
use std::collections::HashMap;

/// The word list built into this crate, best words first, one per line.
pub const BUILT_IN_WORDS: &str = include_str!("../data/words.txt");

fn skeleton(w: &str) -> String {
    w.chars().filter(|c| !('\u{10D22}'..='\u{10D27}').contains(c)).collect()
}

/// Finds words that complete what is being typed.
pub struct Suggester {
    words: Vec<String>,
    skel: Vec<String>,
    by_first: HashMap<char, Vec<u32>>,
}

impl Suggester {
    /// Builds a suggester from a list with one word per line, best first.
    /// Words that break the vowel carrier rule are left out.
    pub fn new(list: &str) -> Self {
        let mut words = Vec::new();
        let mut skel = Vec::new();
        let mut by_first: HashMap<char, Vec<u32>> = HashMap::new();
        for w in list.lines().map(str::trim).filter(|w| !w.is_empty()) {
            if w.contains("\u{10D00}\u{10D23}") {
                continue;
            }
            let s = skeleton(w);
            if let Some(f) = s.chars().next() {
                by_first.entry(f).or_default().push(words.len() as u32);
            }
            words.push(w.to_string());
            skel.push(s);
        }
        Suggester { words, skel, by_first }
    }

    /// A suggester with the built-in word list.
    pub fn built_in() -> Self {
        Self::new(BUILT_IN_WORDS)
    }

    /// Number of words.
    pub fn len(&self) -> usize {
        self.words.len()
    }

    /// True when the list is empty.
    pub fn is_empty(&self) -> bool {
        self.words.is_empty()
    }

    /// The word being typed: the run of script letters right before the cursor.
    pub fn current_word(before: &str) -> &str {
        let mut start = before.len();
        for (i, c) in before.char_indices().rev() {
            if is_script_letter(c) {
                start = i;
            } else {
                break;
            }
        }
        &before[start..]
    }

    /// Up to `max` suggestions for the text before the cursor, best first.
    /// Words with the same letters come first, then longer words.
    pub fn suggest(&self, before: &str, max: usize) -> Vec<&str> {
        let w = Self::current_word(before);
        let mut out: Vec<&str> = Vec::new();
        if w.is_empty() || max == 0 {
            return out;
        }
        let k = skeleton(w);
        let first = match k.chars().next() {
            Some(c) => c,
            None => return out,
        };
        let idx = match self.by_first.get(&first) {
            Some(v) => v,
            None => return out,
        };
        for &i in idx {
            let i = i as usize;
            if out.len() >= max {
                return out;
            }
            if self.skel[i] == k && self.words[i] != w && !out.contains(&self.words[i].as_str()) {
                out.push(&self.words[i]);
            }
        }
        for &i in idx {
            let i = i as usize;
            if out.len() >= max {
                break;
            }
            if self.skel[i] != k && self.skel[i].starts_with(&k) && !out.contains(&self.words[i].as_str()) {
                out.push(&self.words[i]);
            }
        }
        out
    }
}
