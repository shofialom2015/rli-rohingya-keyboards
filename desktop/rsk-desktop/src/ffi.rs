//! C interface for the Windows (C++), macOS (Swift) and Linux (C) shells.
//! All strings are UTF-8 and NUL-terminated. Every string returned must be freed with [`rsk_free`].
#![allow(unsafe_code)]
use crate::*;
use std::ffi::{c_char, CStr, CString};

/// Answer to a key press.
#[repr(C)]
pub struct RskResult {
    /// 0 = pass the key to the application, 1 = swallow it, 2 = apply the edit.
    pub action: i32,
    /// Characters (Unicode scalar values) to remove before the cursor.
    pub delete_chars: u32,
    /// The same amount in UTF-16 code units (Windows, macOS).
    pub delete_utf16: u32,
    /// Text to insert (UTF-8), or null. Free with `rsk_free`.
    pub insert: *mut c_char,
}

/// Reads the text before the cursor (or a chosen word) from the shell.
///
/// # Safety
/// `p` must be null or point to a NUL-terminated string that stays valid for the duration of the call.
unsafe fn text(p: *const c_char) -> String {
    if p.is_null() {
        return String::new();
    }
    // SAFETY: guaranteed by the caller (see above).
    let s = unsafe { CStr::from_ptr(p) }.to_string_lossy();
    // Only the end matters to the rules: keep the last 64 characters.
    let n = s.chars().count();
    s.chars().skip(n.saturating_sub(64)).collect()
}
fn field(f: i32) -> Field {
    if f == 1 {
        Field::Plain
    } else {
        Field::Text
    }
}
fn result(before: &str, e: Option<Edit>, swallow: bool) -> RskResult {
    match e {
        None => RskResult {
            action: if swallow { 1 } else { 0 },
            delete_chars: 0,
            delete_utf16: 0,
            insert: std::ptr::null_mut(),
        },
        Some(e) => RskResult {
            action: 2,
            delete_chars: e.delete as u32,
            delete_utf16: utf16_len_of_last(before, e.delete) as u32,
            insert: CString::new(e.insert.replace('\0', "")).map(CString::into_raw).unwrap_or(std::ptr::null_mut()),
        },
    }
}

/// A key press. `platform`: 0 Windows, 1 Mac, 2 Linux. `mods`: bit 0 Shift, bit 1 AltGr/Option.
/// `field`: 0 ordinary text, 1 password/address/number (nothing added automatically).
/// Ctrl, Alt (not AltGr) and Cmd shortcuts must not be sent here.
///
/// # Safety
/// `before` must be null or point to a NUL-terminated string that stays valid for the duration of the call.
#[no_mangle]
pub unsafe extern "C" fn rsk_press(
    before: *const c_char,
    platform: i32,
    code: u32,
    mods: u32,
    field_kind: i32,
) -> RskResult {
    // A panic must never cross into the host application: on any internal error the key is passed on unchanged.
    std::panic::catch_unwind(|| press_inner(&text(before), platform, code, mods, field_kind))
        .unwrap_or_else(|_| result("", None, false))
}
fn press_inner(b: &str, platform: i32, code: u32, mods: u32, field_kind: i32) -> RskResult {
    let p = match platform {
        0 => Platform::Windows,
        1 => Platform::Mac,
        _ => Platform::Linux,
    };
    let m = Mods { shift: mods & 1 != 0, altgr: mods & 2 != 0 };
    match key_index(p, code) {
        None => result(b, None, false),
        Some(k) => match press(b, k, m, field(field_kind)) {
            Outcome::PassThrough => result(b, None, false),
            Outcome::Swallow => result(b, None, true),
            Outcome::Type(e) => result(b, Some(e), false),
        },
    }
}

/// Before Enter or Tab goes to the application: the automatic Sakin, if any. Action 0 = nothing to do.
///
/// # Safety
/// `before` must be null or point to a NUL-terminated string that stays valid for the duration of the call.
#[no_mangle]
pub unsafe extern "C" fn rsk_end_of_line(before: *const c_char, field_kind: i32) -> RskResult {
    std::panic::catch_unwind(|| {
        let b = text(before);
        let e = end_of_line(&b, field(field_kind));
        result(&b, e, false)
    })
    .unwrap_or_else(|_| result("", None, false))
}

/// Word suggestions (same list and rules as the phone), separated by U+0001,
/// or null when there are none. `field` as in [`rsk_press`]. Free with [`rsk_free`].
///
/// # Safety
/// `before` must be null or point to a NUL-terminated string that stays valid for the duration of the call.
#[no_mangle]
pub unsafe extern "C" fn rsk_suggest(before: *const c_char, max: u32, field_kind: i32) -> *mut c_char {
    std::panic::catch_unwind(|| {
        let v = suggestions(&text(before), max as usize, field(field_kind));
        if v.is_empty() {
            return std::ptr::null_mut();
        }
        CString::new(v.join("\u{1}").replace('\0', "")).map(CString::into_raw).unwrap_or(std::ptr::null_mut())
    })
    .unwrap_or(std::ptr::null_mut())
}

/// The edit for a chosen suggestion: always action 2 (delete, then insert).
///
/// # Safety
/// `before` and `choice` must each be null or point to a NUL-terminated string that stays valid for the duration
/// of the call.
#[no_mangle]
pub unsafe extern "C" fn rsk_pick(before: *const c_char, choice: *const c_char) -> RskResult {
    std::panic::catch_unwind(|| {
        let b = text(before);
        let c = text(choice);
        result(&b, Some(pick(&b, &c)), false)
    })
    .unwrap_or_else(|_| result("", None, false))
}

/// Frees a string returned by this library.
///
/// # Safety
/// `p` must be null or a string returned by this library that has not been freed yet.
#[no_mangle]
pub unsafe extern "C" fn rsk_free(p: *mut c_char) {
    if !p.is_null() {
        // SAFETY: guaranteed by the caller: p came from CString::into_raw in this library and is freed once.
        drop(unsafe { CString::from_raw(p) });
    }
}

/// Library version, static string (do not free).
#[no_mangle]
pub extern "C" fn rsk_version() -> *const c_char {
    c"RLI Rohingya Phonetic for computers 2.0.0".as_ptr()
}

/// Web page: one key by key number (index into the key table), or 9999 for "end of line" (Enter).
/// Returns "action\tdelete_chars\tinsert" (free with `rsk_free`).
///
/// # Safety
/// `before` must be null or point to a NUL-terminated string that stays valid for the duration of the call.
#[no_mangle]
pub unsafe extern "C" fn rsk_web_press(before: *const c_char, key: u32, mods: u32, field_kind: i32) -> *mut c_char {
    let out = std::panic::catch_unwind(|| {
        let b = text(before);
        let f = field(field_kind);
        if key == 9999 {
            return match end_of_line(&b, f) {
                Some(e) => format!("2\t{}\t{}", e.delete, e.insert),
                None => "0\t0\t".to_string(),
            };
        }
        let m = Mods { shift: mods & 1 != 0, altgr: mods & 2 != 0 };
        match press(&b, key as usize, m, f) {
            Outcome::PassThrough => "0\t0\t".to_string(),
            Outcome::Swallow => "1\t0\t".to_string(),
            Outcome::Type(e) => format!("2\t{}\t{}", e.delete, e.insert),
        }
    })
    .unwrap_or_else(|_| "0\t0\t".to_string());
    CString::new(out.replace('\0', "")).map(CString::into_raw).unwrap_or(std::ptr::null_mut())
}

/// Web page: memory for a string of `n` bytes (the page writes UTF-8 + NUL into it).
#[no_mangle]
pub extern "C" fn rsk_alloc(n: usize) -> *mut u8 {
    let mut v = vec![0u8; n.max(1)];
    let p = v.as_mut_ptr();
    std::mem::forget(v);
    p
}

/// Web page: frees memory from `rsk_alloc`.
///
/// # Safety
/// `p` must be null or a block returned by [`rsk_alloc`] for the same `n`, not yet freed.
#[no_mangle]
pub unsafe extern "C" fn rsk_dealloc(p: *mut u8, n: usize) {
    if !p.is_null() {
        // SAFETY: guaranteed by the caller (see above).
        drop(unsafe { Vec::from_raw_parts(p, n.max(1), n.max(1)) });
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn ffi_round_trip() {
        // SAFETY: every pointer below is a valid NUL-terminated string or a string returned by this library.
        unsafe {
            let r = rsk_press(c"\u{10D01}\u{10D1D}\u{10D01}".as_ptr(), 2, 57, 0, 0);
            assert_eq!(r.action, 2);
            let s = CStr::from_ptr(r.insert).to_str().unwrap().to_owned();
            rsk_free(r.insert);
            assert_eq!(s, "\u{10D22} ");
            let r = rsk_press(std::ptr::null(), 0, 0x50, 1, 0);
            assert_eq!(r.action, 1);
            // The public source ships no word list (engine-rust/rsk-core/data/README.md): suggestions are checked only
            // when a list is built in.
            if rsk_core::suggest::BUILT_IN_WORDS.trim().is_empty() {
                return;
            }
            let p = rsk_suggest(c"\u{10D11}".as_ptr(), 3, 0);
            assert!(!p.is_null());
            let list = CStr::from_ptr(p).to_str().unwrap().to_owned();
            rsk_free(p);
            let first = CString::new(list.split('\u{1}').next().unwrap()).unwrap();
            let r = rsk_pick(c"\u{10D11}".as_ptr(), first.as_ptr());
            assert_eq!((r.action, r.delete_chars, r.delete_utf16), (2, 1, 2));
            rsk_free(r.insert);
            assert!(rsk_suggest(c"\u{10D11}".as_ptr(), 3, 1).is_null());
        }
    }
}
