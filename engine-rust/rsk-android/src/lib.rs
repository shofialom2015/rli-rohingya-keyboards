//! JNI bridge for the Android keyboard of Rohingya Keyboard by RLI.
//!
//! Every function takes plain strings and returns plain strings or numbers.
//! The bridge keeps no state except the built-in word list, opens no file,
//! uses no network and stores nothing that is typed.
//!
//! Fields in returned strings are separated by U+0001.

use jni::objects::{JClass, JString};
use jni::sys::{jboolean, jint, jstring, JNI_TRUE};
use jni::JNIEnv;
use rsk_core::{cursor, layout, put, rules::Field, Suggester};
use std::panic::{catch_unwind, AssertUnwindSafe};
use std::sync::OnceLock;

/// Runs `f`; if the engine ever panics, the keyboard keeps running and gets the fallback value.
fn guard<T>(fallback: T, f: impl FnOnce() -> T) -> T {
    catch_unwind(AssertUnwindSafe(f)).unwrap_or(fallback)
}

const SEP: &str = "\u{1}";

fn words() -> &'static Suggester {
    static W: OnceLock<Suggester> = OnceLock::new();
    W.get_or_init(Suggester::built_in)
}

fn get(env: &mut JNIEnv, s: &JString) -> String {
    env.get_string(s).map(|v| v.into()).unwrap_or_default()
}

fn out(env: &mut JNIEnv, s: &str) -> jstring {
    match env.new_string(s) {
        Ok(v) => v.into_raw(),
        Err(_) => std::ptr::null_mut(),
    }
}

/// Types one key. Returns "delete U+0001 insert U+0001 message U+0001 sakinAdded(0|1)".
#[no_mangle]
pub extern "system" fn Java_com_shofialom_rohingyakeyboard_Engine_nPut<'a>(
    mut env: JNIEnv<'a>,
    _c: JClass<'a>,
    before: JString<'a>,
    input: JString<'a>,
    text_field: jboolean,
) -> jstring {
    guard(std::ptr::null_mut(), || {
        let b = get(&mut env, &before);
        let i = get(&mut env, &input);
        let f = if text_field == JNI_TRUE { Field::Text } else { Field::Plain };
        let e = put(&b, &i, f);
        let msg = e.blocked.map(|x| x.message()).unwrap_or_default();
        let r = format!("{}{SEP}{}{SEP}{}{SEP}{}", e.delete, e.insert, msg, if e.sakin_added { 1 } else { 0 });
        out(&mut env, &r)
    })
}

/// Number of characters (code points) that Delete removes before the cursor.
#[no_mangle]
pub extern "system" fn Java_com_shofialom_rohingyakeyboard_Engine_nDeleteLen<'a>(
    mut env: JNIEnv<'a>,
    _c: JClass<'a>,
    before: JString<'a>,
) -> jint {
    guard(1, || {
        let b = get(&mut env, &before);
        rsk_core::delete_len(&b) as jint
    })
}

/// Up to `max` word suggestions, separated by U+0001.
#[no_mangle]
pub extern "system" fn Java_com_shofialom_rohingyakeyboard_Engine_nSuggest<'a>(
    mut env: JNIEnv<'a>,
    _c: JClass<'a>,
    before: JString<'a>,
    max: jint,
) -> jstring {
    guard(std::ptr::null_mut(), || {
        let b = get(&mut env, &before);
        // Arithmetic first: "4+5=" offers "= 9" (inserted without replacing anything).
        if let Some(res) = rsk_core::calc::result(&b) {
            return out(&mut env, &format!("= {}", res));
        }
        let v = words().suggest(&b, max.clamp(0, 8) as usize);
        let r = v.join(SEP);
        out(&mut env, &r)
    })
}

/// The length in code points of the word being typed before the cursor.
#[no_mangle]
pub extern "system" fn Java_com_shofialom_rohingyakeyboard_Engine_nCurrentWordLen<'a>(
    mut env: JNIEnv<'a>,
    _c: JClass<'a>,
    before: JString<'a>,
) -> jint {
    guard(0, || {
        let b = get(&mut env, &before);
        Suggester::current_word(&b).chars().count() as jint
    })
}

/// The hold-menu choices of a key, separated by U+0001.
#[no_mangle]
pub extern "system" fn Java_com_shofialom_rohingyakeyboard_Engine_nHold<'a>(
    mut env: JNIEnv<'a>,
    _c: JClass<'a>,
    key: JString<'a>,
) -> jstring {
    guard(std::ptr::null_mut(), || {
        let k = get(&mut env, &key);
        let mut it = k.chars();
        let r = match (it.next(), it.next()) {
            (Some(c), None) => layout::hold(c).join(SEP),
            _ => String::new(),
        };
        out(&mut env, &r)
    })
}

/// Code points to step back so the cursor never lands inside a letter and its marks.
#[no_mangle]
pub extern "system" fn Java_com_shofialom_rohingyakeyboard_Engine_nStepBack<'a>(
    mut env: JNIEnv<'a>,
    _c: JClass<'a>,
    before: JString<'a>,
) -> jint {
    guard(1, || {
        let b = get(&mut env, &before);
        cursor::step_back(&b) as jint
    })
}

/// Code points to step forward so the cursor never lands inside a letter and its marks.
#[no_mangle]
pub extern "system" fn Java_com_shofialom_rohingyakeyboard_Engine_nStepForward<'a>(
    mut env: JNIEnv<'a>,
    _c: JClass<'a>,
    after: JString<'a>,
) -> jint {
    guard(1, || {
        let a = get(&mut env, &after);
        cursor::step_forward(&a) as jint
    })
}
