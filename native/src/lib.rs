mod ledger;
mod period;
mod storage;

use ledger::{Action, Entry};
use period::Period;
use serde::Deserialize;
use std::ffi::{c_char, CStr, CString};
use std::path::PathBuf;
use std::sync::Mutex;

type Result<T> = std::result::Result<T, &'static str>;

#[derive(Deserialize)]
struct Request {
    path: PathBuf,
    #[serde(default = "default_currency")]
    currency: String,
    month: String,
    start: Option<String>,
    end: Option<String>,
    action: Action,
    id: Option<i64>,
    entry: Option<Entry>,
}

fn default_currency() -> String {
    "IDR".to_owned()
}

// Keep the original rupiah file in place. Only fixed suffixes may select a
// sibling file, including for edit/delete requests that reuse a local ID.
fn ledger_path(mut base: PathBuf, currency: &str) -> Result<PathBuf> {
    if !base.is_absolute() || base.file_name().is_none() {
        return Err("invalidPath");
    }
    let suffix = match currency {
        "IDR" => "",
        "USD" => ".USD",
        "CNY" => ".CNY",
        "JPY" => ".JPY",
        _ => return Err("invalidEntry"),
    };
    base.as_mut_os_string().push(suffix);
    Ok(base)
}

// Dart isolates share the library. Serialize the entire read-modify-write cycle.
static ACCESS: Mutex<()> = Mutex::new(());

fn execute(input: &[u8]) -> Result<String> {
    let request: Request = serde_json::from_slice(input).map_err(|_| "invalidEntry")?;
    let period = Period::new(&request.month, request.start, request.end)?;
    let path = ledger_path(request.path, &request.currency)?;
    let _lock = ACCESS.lock().unwrap_or_else(|err| err.into_inner());
    let mut ledger = storage::load(&path)?;
    let changed = ledger.apply(request.action, request.id, request.entry)?;
    // Verify totals and prepare the exact response before committing any edits.
    let summary = ledger.summary(period, request.currency)?;
    let output = serde_json::to_string(&summary).map_err(|_| "summaryFailed")?;
    if changed {
        storage::save(&path, &ledger)?;
    }
    Ok(output)
}

/// Receives one JSON request. Release the returned string with `saku_free`.
///
/// # Safety
/// A non-null input must point to a readable NUL-terminated string for the call.
#[no_mangle]
pub unsafe extern "C" fn saku_call(input: *const c_char) -> *mut c_char {
    std::panic::catch_unwind(|| {
        let result = if input.is_null() {
            Err("emptyRequest")
        } else {
            execute(unsafe { CStr::from_ptr(input) }.to_bytes())
        };
        let output = result
            .unwrap_or_else(|error| serde_json::json!({ "ok": false, "error": error }).to_string());
        // JSON escapes embedded NUL characters in strings.
        CString::new(output).unwrap().into_raw()
    })
    .unwrap_or_else(|_| {
        CString::new(r#"{"ok":false,"error":"internalError"}"#)
            .unwrap()
            .into_raw()
    })
}

/// # Safety
/// Pass null or an unmodified pointer returned by saku_call, exactly once.
#[no_mangle]
pub unsafe extern "C" fn saku_free(pointer: *mut c_char) {
    if !pointer.is_null() {
        drop(unsafe { CString::from_raw(pointer) });
    }
}

#[cfg(test)]
mod tests;
