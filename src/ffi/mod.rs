//! C ABI for the Flutter client. Both allocation and release stay in Rust.
use crate::parse;
use std::ffi::{CStr, CString, c_char};

/// # Safety
/// The caller supplies a live, NUL-terminated UTF-8 string for this call.
/// Release the returned JSON string once using pw_free.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn pw_parse(input: *const c_char) -> *mut c_char {
    if input.is_null() {
        return std::ptr::null_mut();
    }
    let Ok(text) = (unsafe { CStr::from_ptr(input) }).to_str() else {
        return std::ptr::null_mut();
    };
    let Ok(bytes) = serde_json::to_vec(&parse(text)) else {
        return std::ptr::null_mut();
    };
    CString::new(bytes).map_or(std::ptr::null_mut(), CString::into_raw)
}

/// # Safety
/// Only pass null or an unfreed pointer returned by pw_parse.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn pw_free(output: *mut c_char) {
    if !output.is_null() {
        drop(unsafe { CString::from_raw(output) });
    }
}
