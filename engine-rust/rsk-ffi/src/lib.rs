//! C interface of the Rohingya Script keyboard engine (rsk-core) for the iPhone keyboard extension.
//!
//! Text is passed as arrays of Unicode scalar values (UTF-32). Every function checks its pointers and
//! lengths, never writes past the capacity it is given, keeps no typed text and uses no network.
use rsk_core::{cursor, delete_len, put, Field, Suggester};
use std::sync::OnceLock;

/// Longest text that is read. The rules only need the end of the text before the cursor.
const MAX_IN: usize = 4096;

/// Reads up to `n` (at most [`MAX_IN`]) scalar values as text; invalid values are skipped.
///
/// # Safety
/// `p` must be null or point to at least `n` readable `u32` values.
unsafe fn read(p: *const u32, n: usize) -> String {
    if p.is_null() || n == 0 {
        return String::new();
    }
    let n = n.min(MAX_IN);
    // SAFETY: the caller passes a valid array of at least n values (null checked above, length capped).
    let s = unsafe { std::slice::from_raw_parts(p, n) };
    s.iter().filter_map(|&u| char::from_u32(u)).collect()
}

/// Writes characters as scalar values into `out`, at most `cap` of them, and returns how many were written.
///
/// # Safety
/// `out` must be null or point to at least `cap` writable `u32` values.
unsafe fn write_u32(src: impl Iterator<Item = char>, out: *mut u32, cap: usize) -> usize {
    if out.is_null() {
        return 0;
    }
    let mut i = 0;
    for c in src {
        if i >= cap {
            break;
        }
        // SAFETY: i < cap, and the caller's buffer holds cap values.
        unsafe { *out.add(i) = c as u32 };
        i += 1;
    }
    i
}

/// Result of one key press.
#[repr(C)]
pub struct RskEdit {
    /// Characters (scalar values) to remove before the cursor.
    pub delete_count: u32,
    /// Number of values written to the insert buffer.
    pub insert_len: u32,
    /// 1 when Sakin was added automatically.
    pub sakin_added: u8,
    /// Number of bytes (UTF-8) written to the message buffer; 0 when the key was allowed.
    pub message_len: u32,
}

/// Types `input` after `before`. `plain` = 1 for web, email, password and number boxes.
///
/// # Safety
/// Every pointer must be null or point to at least as many values as its length or capacity argument says.
#[no_mangle]
pub unsafe extern "C" fn rsk_put(
    before: *const u32,
    before_len: usize,
    input: *const u32,
    input_len: usize,
    plain: u8,
    out_insert: *mut u32,
    insert_cap: usize,
    out_message: *mut u8,
    message_cap: usize,
) -> RskEdit {
    let b = read(before, before_len);
    let i = read(input, input_len.min(16));
    let e = put(&b, &i, if plain != 0 { Field::Plain } else { Field::Text });
    let n = write_u32(e.insert.chars(), out_insert, insert_cap);
    let mut m = 0;
    if let Some(bl) = e.blocked {
        if !out_message.is_null() {
            let msg = bl.message();
            let bytes = msg.as_bytes();
            m = bytes.len().min(message_cap);
            // SAFETY: m <= message_cap, the size of the caller's buffer.
            unsafe { std::ptr::copy_nonoverlapping(bytes.as_ptr(), out_message, m) };
        }
    }
    RskEdit {
        delete_count: e.delete as u32,
        insert_len: n as u32,
        sakin_added: e.sakin_added as u8,
        message_len: m as u32,
    }
}

/// How many characters the Delete key removes.
///
/// # Safety
/// `before` must be null or point to at least `before_len` readable values.
#[no_mangle]
pub unsafe extern "C" fn rsk_delete_len(before: *const u32, before_len: usize) -> usize {
    delete_len(&read(before, before_len))
}

/// Characters to step back to the previous allowed cursor place.
///
/// # Safety
/// `before` must be null or point to at least `before_len` readable values.
#[no_mangle]
pub unsafe extern "C" fn rsk_step_back(before: *const u32, before_len: usize) -> usize {
    cursor::step_back(&read(before, before_len))
}

/// Characters to step forward to the next allowed cursor place.
///
/// # Safety
/// `after` must be null or point to at least `after_len` readable values.
#[no_mangle]
pub unsafe extern "C" fn rsk_step_forward(after: *const u32, after_len: usize) -> usize {
    cursor::step_forward(&read(after, after_len))
}

fn words() -> &'static Suggester {
    static W: OnceLock<Suggester> = OnceLock::new();
    W.get_or_init(Suggester::built_in)
}

/// Loads the word list now, so the first suggestion is instant. Returns the number of words.
#[no_mangle]
pub extern "C" fn rsk_prepare() -> usize {
    words().len()
}

/// Writes up to `max` suggestions, one after another, into `out`; their lengths go into `lens`.
/// Returns the number of suggestions written.
///
/// # Safety
/// `before` must be null or hold `before_len` values; `out` must hold `out_cap` and `lens` `lens_cap` writable values.
#[no_mangle]
pub unsafe extern "C" fn rsk_suggest(
    before: *const u32,
    before_len: usize,
    max: usize,
    out: *mut u32,
    out_cap: usize,
    lens: *mut u32,
    lens_cap: usize,
) -> usize {
    if out.is_null() || lens.is_null() {
        return 0;
    }
    let b = read(before, before_len);
    let mut used = 0;
    let mut k = 0;
    for w in words().suggest(&b, max.min(lens_cap)) {
        let len = w.chars().count();
        if used + len > out_cap || k >= lens_cap {
            break;
        }
        // SAFETY: used + len <= out_cap, so the write stays inside `out`; k < lens_cap.
        let n = write_u32(w.chars(), unsafe { out.add(used) }, len);
        unsafe { *lens.add(k) = n as u32 };
        used += n;
        k += 1;
    }
    k
}

/// Result of a sum such as `4+5=` at the end of the text before the cursor (rsk_core::calc).
/// Writes the result into `out` and returns its length, or 0 when there is nothing to offer.
///
/// # Safety
/// `before` must be null or hold `before_len` readable values; `out` must be null or hold `out_cap` writable values.
#[no_mangle]
pub unsafe extern "C" fn rsk_calc(before: *const u32, before_len: usize, out: *mut u32, out_cap: usize) -> usize {
    match rsk_core::calc::result(&read(before, before_len)) {
        Some(r) => {
            let n = r.chars().count();
            if n > out_cap {
                0
            } else {
                write_u32(r.chars(), out, out_cap)
            }
        }
        None => 0,
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    fn u(s: &str) -> Vec<u32> {
        s.chars().map(|c| c as u32).collect()
    }
    #[test]
    fn put_auto_sakin_and_message() {
        // SAFETY: every pointer comes from a local array or vector at least as long as the length passed.
        unsafe {
            let b = u("\u{10D01}\u{10D1D}\u{10D13}");
            let mut ins = [0u32; 8];
            let mut msg = [0u8; 64];
            let e = rsk_put(b.as_ptr(), b.len(), [0x20u32].as_ptr(), 1, 0, ins.as_mut_ptr(), 8, msg.as_mut_ptr(), 64);
            assert_eq!((e.delete_count, e.insert_len, e.sakin_added, e.message_len), (0, 2, 1, 0));
            assert_eq!(&ins[..2], &[0x10D22, 0x20]);
            // Free marks: no mark is ever refused.
            let b = u(" ");
            let e =
                rsk_put(b.as_ptr(), b.len(), [0x10D25u32].as_ptr(), 1, 0, ins.as_mut_ptr(), 8, msg.as_mut_ptr(), 64);
            // No message is written.
            assert_eq!((e.insert_len, e.message_len, ins[0]), (1, 0, 0x10D25));
        }
    }
    #[test]
    fn buffers_are_never_overrun() {
        // SAFETY: every pointer comes from a local array or vector at least as long as the length passed.
        unsafe {
            let b = u("\u{10D13}");
            let mut ins = [7u32; 2];
            let e =
                rsk_put(b.as_ptr(), b.len(), [0x20u32].as_ptr(), 1, 0, ins.as_mut_ptr(), 1, std::ptr::null_mut(), 0);
            assert_eq!(e.insert_len, 1);
            assert_eq!(ins[1], 7);
            let e =
                rsk_put(std::ptr::null(), 5, std::ptr::null(), 3, 0, std::ptr::null_mut(), 0, std::ptr::null_mut(), 0);
            assert_eq!(e.insert_len, 0);
            let bad = [0xD800u32, 0x110000, 0x10D13];
            assert_eq!(rsk_delete_len(bad.as_ptr(), 3), 1);
            let mut msg = [9u8; 4];
            let b = u(" ");
            let e = rsk_put(b.as_ptr(), 1, [0x10D25u32].as_ptr(), 1, 0, ins.as_mut_ptr(), 2, msg.as_mut_ptr(), 3);
            assert_eq!((e.message_len, msg[0], msg[3]), (0, 9, 9));
        }
    }
    #[test]
    fn calc_offers_result() {
        // SAFETY: every pointer comes from a local array or vector at least as long as the length passed.
        unsafe {
            let b = u("4+5=");
            let mut out = [0u32; 16];
            let n = rsk_calc(b.as_ptr(), b.len(), out.as_mut_ptr(), 16);
            assert_eq!(&out[..n], &u("9")[..]);
            let b = u("4/0=");
            assert_eq!(rsk_calc(b.as_ptr(), b.len(), out.as_mut_ptr(), 16), 0);
            assert_eq!(rsk_calc(std::ptr::null(), 3, std::ptr::null_mut(), 0), 0);
        }
    }
    #[test]
    fn suggestions() {
        // SAFETY: every pointer comes from a local array or vector at least as long as the length passed.
        unsafe {
            // The word list is not part of the public source; the RLI builds add it.
            if rsk_prepare() == 0 {
                return;
            }
            let b = u("\u{10D11}");
            let mut out = [0u32; 256];
            let mut lens = [0u32; 3];
            let n = rsk_suggest(b.as_ptr(), b.len(), 3, out.as_mut_ptr(), 256, lens.as_mut_ptr(), 3);
            assert!(n > 0 && n <= 3);
            assert_eq!(rsk_suggest(b.as_ptr(), b.len(), 3, out.as_mut_ptr(), 1, lens.as_mut_ptr(), 3), 0);
        }
    }
}
