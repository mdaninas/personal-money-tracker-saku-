use super::*;
use serde_json::{json, Value};
use std::fs;
use std::sync::atomic::{AtomicUsize, Ordering};

struct Book(PathBuf);

impl Book {
    fn new() -> Self {
        static NEXT: AtomicUsize = AtomicUsize::new(0);
        let directory = PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("target/test-books");
        fs::create_dir_all(&directory).unwrap();
        let path = directory.join(format!(
            "{}-{}.json",
            std::process::id(),
            NEXT.fetch_add(1, Ordering::Relaxed)
        ));
        Self(path)
    }

    fn call(&self, mut request: Value) -> Value {
        request["path"] = json!(self.0);
        if request.get("month").is_none() {
            request["month"] = json!("2026-01");
        }
        let json = CString::new(request.to_string()).unwrap();
        unsafe { response(saku_call(json.as_ptr())) }
    }

    fn add(&self, kind: &str, category: &str, amount: i64, date: &str) -> Value {
        self.call(json!({
            "action":"add",
            "entry":{"kind":kind, "amount":amount, "category":category, "date":date}
        }))
    }

    fn range(&self, start: &str, end: &str) -> Value {
        self.call(json!({"action":"view", "month":&end[..7], "start":start, "end":end}))
    }
}

impl Drop for Book {
    fn drop(&mut self) {
        for currency in ["IDR", "USD", "CNY", "JPY"] {
            let _ = fs::remove_file(ledger_path(self.0.clone(), currency).unwrap());
        }
    }
}

unsafe fn response(pointer: *mut c_char) -> Value {
    assert!(!pointer.is_null());
    let data = serde_json::from_slice(unsafe { CStr::from_ptr(pointer) }.to_bytes());
    unsafe { saku_free(pointer) };
    data.unwrap()
}

#[test]
fn empty_book_and_year_boundary() {
    let book = Book::new();
    let output = book.call(json!({"action":"view"}));
    assert_eq!(output["ok"], true);
    assert_eq!(output["balance"], 0);
    assert_eq!(output["count"], 0);
    assert_eq!(output["entries"], json!([]));
    assert_eq!(output["categories"], json!([]));
    assert_eq!(output["months"].as_array().unwrap().len(), 6);
    assert_eq!(output["months"][0]["month"], "2025-08");
    assert_eq!(output["months"][5]["month"], "2026-01");
    assert!(!book.0.exists());
}

#[test]
fn original_rupiah_file_is_used_with_or_without_the_currency_field() {
    let book = Book::new();
    let original = r#"{"version":1,"next_id":2,"entries":[{"id":1,"kind":"expense","amount":42000,"category":"food","date":"2026-01-01","note":"Makan"}]}"#;
    fs::write(&book.0, original).unwrap();
    let legacy = book.call(json!({"action":"view"}));
    assert_eq!(legacy["currency"], "IDR");
    assert_eq!(legacy["balance"], -42_000);
    assert_eq!(legacy, book.call(json!({"action":"view","currency":"IDR"})));
    for code in ["USD", "CNY", "JPY"] {
        let empty = book.call(json!({"action":"view","currency":code}));
        assert_eq!(empty["currency"], code);
        assert_eq!(empty["count"], 0);
    }
    assert_eq!(fs::read_to_string(&book.0).unwrap(), original);
}

#[test]
fn currency_files_keep_separate_ids_totals_edits_and_deletions() {
    let book = Book::new();
    let balances = [("IDR", 40_000), ("USD", 125), ("CNY", 99), ("JPY", 500)];
    for (code, amount) in balances {
        let added = book.call(json!({
            "action":"add","currency":code,
            "entry":{"kind":"income","amount":amount,"category":"salary","date":"2026-01-05"}
        }));
        assert_eq!(added["entries"][0]["id"], 1);
        assert_eq!(added["currency"], code);
        assert_eq!(added["balance"], amount);
    }
    let edited = book.call(json!({
        "action":"edit","id":1,"currency":"USD",
        "entry":{"kind":"expense","amount":1,"category":"food","date":"2026-01-05"}
    }));
    assert_eq!(edited["balance"], -1);
    assert_eq!(edited["categories"][0]["amount"], 1);
    let deleted = book.call(json!({"action":"delete","currency":"JPY","id":1}));
    assert_eq!(deleted["count"], 0);
    for (code, expected) in [("IDR", 40_000), ("USD", -1), ("CNY", 99), ("JPY", 0)] {
        let view = book.call(json!({
            "action":"view","currency":code,"start":"2026-01-05","end":"2026-01-05"
        }));
        assert_eq!(view["currency"], code);
        assert_eq!(view["net"], expected);
        assert_eq!(view["balance"], expected);
        assert_eq!(
            view["months"][0]["expense"],
            if code == "USD" { 1 } else { 0 }
        );
    }
}

#[test]
fn cents_and_fen_use_integer_arithmetic_and_minor_unit_limits() {
    let book = Book::new();
    for code in ["USD", "CNY"] {
        let add = |amount: Value| {
            book.call(json!({
                "action":"add","currency":code,
                "entry":{"kind":"income","amount":amount,"category":"salary","date":"2026-01-01"}
            }))
        };
        assert_eq!(add(json!(1))["income"], 1);
        assert_eq!(add(json!(99))["income"], 100);
        for invalid in [json!(0), json!(0.01), json!(1_000_000_000_000_i64)] {
            assert_eq!(add(invalid)["ok"], false);
        }
        assert_eq!(
            add(json!(999_999_999_999_i64))["income"],
            1_000_000_000_099_i64
        );
    }
}

#[test]
fn unsupported_currencies_never_fall_back_to_the_original_book() {
    let book = Book::new();
    book.add("income", "salary", 10_000, "2026-01-01");
    let original = fs::read(&book.0).unwrap();
    for code in [
        json!(""),
        json!("usd"),
        json!("EUR"),
        json!("../USD"),
        json!(null),
        json!({"USD":null}),
    ] {
        let result = book.call(json!({"action":"delete","currency":code,"id":1}));
        assert_eq!(result["error"], "invalidEntry");
    }
    assert_eq!(fs::read(&book.0).unwrap(), original);
}

#[test]
fn balance_includes_other_months_and_selected_month_is_sorted() {
    let book = Book::new();
    book.add("income", "salary", 5_000_000, "2025-07-20");
    book.add("expense", "fun", 15_000, "2025-12-31");
    book.add("income", "bonus", 100_000, "2026-01-12");
    book.add("expense", "food", 25_000, "2026-01-13");
    book.add("expense", "transport", 30_000, "2026-01-13");
    book.add("expense", "food", 12_000, "2026-01-02");
    let output = book.call(json!({"action":"view"}));
    assert_eq!(output["balance"], 5_018_000);
    assert_eq!(output["income"], 100_000);
    assert_eq!(output["expense"], 67_000);
    assert_eq!(output["net"], 33_000);
    assert_eq!(output["start"], Value::Null);
    assert_eq!(output["end"], Value::Null);
    assert_eq!(output["count"], 6);
    assert_eq!(output["months"][4]["expense"], 15_000);
    assert_eq!(output["months"][5]["income"], 100_000);
    assert_eq!(output["months"][5]["expense"], 67_000);
    let ids: Vec<_> = output["entries"]
        .as_array()
        .unwrap()
        .iter()
        .map(|e| e["id"].as_i64().unwrap())
        .collect();
    assert_eq!(ids, vec![5, 4, 3, 6]);
    assert_eq!(
        output["categories"],
        json!([
            {"category":"food","amount":37_000},
            {"category":"transport","amount":30_000}
        ])
    );
}

#[test]
fn edits_can_change_kind_and_month_without_reusing_ids() {
    let book = Book::new();
    let result = book.add("expense", "health", 999_999_999_999, "2026-01-01");
    assert_eq!(result["balance"], json!(-999_999_999_999_i64));
    let note = "💰".repeat(100);
    let output = book.call(json!({
        "action":"edit", "id":1,
        "entry":{"kind":"income","amount":1,"category":"other","date":"2025-12-15","note":note}
    }));
    assert_eq!(output["entries"], json!([]));
    assert_eq!(output["months"][4]["income"], 1);
    assert_eq!(output["balance"], 1);
    let edited = book.call(json!({"action":"view","month":"2025-12"}));
    assert_eq!(edited["entries"][0]["note"], note);
    assert_eq!(edited["entries"][0]["id"], 1);
    let deleted = book.call(json!({"action":"delete","id":1}));
    assert_eq!(deleted["balance"], 0);
    assert_eq!(deleted["count"], 0);
    let next = book.add("income", "business", 12_000, "2026-01-01");
    assert_eq!(next["entries"][0]["id"], 2);
}

#[test]
fn invalid_requests_preserve_the_previous_file() {
    let book = Book::new();
    assert_eq!(
        book.add("income", "investment", 1, "2000-02-29")["ok"],
        true
    );
    let original = fs::read(&book.0).unwrap();
    for invalid in [
        book.add("income", "salary", 0, "2026-01-01"),
        book.add("income", "salary", -1, "2026-01-01"),
        book.add("income", "salary", 1_000_000_000_000, "2026-01-01"),
        book.add("expense", "bonus", 1000, "2026-01-01"),
        book.add("income", "other", 1000, "1900-02-29"),
        book.add("income", "other", 1000, "2025-04-31"),
        book.add("income", "other", 1000, "2025-01-+1"),
        book.add("income", "other", 1000, "2101-01-01"),
        book.call(json!({"action":"add","entry":{
            "kind":"expense","amount":1,"category":"other","date":"2026-01-01","note":"💰".repeat(101)
        }})),
        book.call(json!({"action":"delete","month":"2026-13","id":1})),
        book.call(json!({"action":"delete","id":2})),
        book.call(json!({"action":"edit","id":1})),
    ] {
        assert_eq!(invalid["ok"], false);
        assert!(!invalid["error"].as_str().unwrap().is_empty());
    }
    assert_eq!(fs::read(&book.0).unwrap(), original);
}

#[test]
fn corrupted_or_incompatible_files_are_never_overwritten() {
    let book = Book::new();
    for data in [
        "{",
        r#"{"version":2,"next_id":1,"entries":[]}"#,
        r#"{"version":1,"next_id":1,"entries":[{"id":1,"kind":"expense","amount":1,"category":"food","date":"2026-01-01"}]}"#,
    ] {
        fs::write(&book.0, data).unwrap();
        assert_eq!(
            book.add("expense", "bills", 5000, "2026-01-15")["ok"],
            false
        );
        assert_eq!(fs::read_to_string(&book.0).unwrap(), data);
    }
}

#[test]
fn failed_temp_write_preserves_existing_transactions() {
    let book = Book::new();
    book.add("income", "salary", 20_000, "2026-01-01");
    let temporary = book.0.with_extension("json.tmp");
    fs::create_dir(&temporary).unwrap();
    let failed = book.call(json!({"action":"delete","id":1}));
    fs::remove_dir(&temporary).unwrap();
    assert_eq!(failed["ok"], false);
    assert_eq!(book.call(json!({"action":"view"}))["balance"], 20_000);
}

#[test]
fn ffi_rejects_null_and_invalid_json() {
    let invalid = CString::new("[]").unwrap();
    unsafe {
        assert_eq!(response(saku_call(std::ptr::null()))["ok"], false);
        assert_eq!(response(saku_call(invalid.as_ptr()))["ok"], false);
        saku_free(std::ptr::null_mut());
    }
}

#[test]
fn inclusive_daily_range_crosses_year_and_preserves_lifetime_totals() {
    let book = Book::new();
    book.add("income", "salary", 1000, "2025-12-29");
    book.add("expense", "food", 120, "2025-12-30");
    book.add("income", "bonus", 50, "2026-01-02");
    book.add("expense", "health", 500, "2026-01-03");
    let result = book.range("2025-12-30", "2026-01-02");
    assert_eq!(result["start"], "2025-12-30");
    assert_eq!(result["end"], "2026-01-02");
    assert_eq!(result["balance"], 430);
    assert_eq!(result["count"], 4);
    assert_eq!(result["income"], 50);
    assert_eq!(result["expense"], 120);
    assert_eq!(result["net"], -70);
    assert_eq!(result["entries"].as_array().unwrap().len(), 2);
    assert_eq!(result["entries"][0]["id"], 3);
    assert_eq!(
        result["categories"],
        json!([{"category":"food","amount":120}])
    );
    assert_eq!(result["months"].as_array().unwrap().len(), 4);
    assert_eq!(result["months"][0]["month"], "2025-12");
    assert_eq!(result["months"][0]["expense"], 120);
    assert_eq!(result["months"][1]["income"], 0);
    assert_eq!(result["months"][2]["expense"], 0);
    assert_eq!(result["months"][3]["month"], "2026-01");
    assert_eq!(result["months"][3]["income"], 50);
}

#[test]
fn single_leap_day_refreshes_after_each_change() {
    let book = Book::new();
    let mut request = json!({
        "action":"add", "month":"2024-02", "start":"2024-02-29", "end":"2024-02-29",
        "entry":{"kind":"income","amount":150,"category":"salary","date":"2024-02-29"}
    });
    let added = book.call(request.clone());
    assert_eq!(
        added["months"],
        json!([{
            "month":"2024-02", "start":"2024-02-29", "end":"2024-02-29", "income":150, "expense":0
        }])
    );
    assert_eq!(added["net"], 150);
    request["action"] = json!("edit");
    request["id"] = json!(1);
    request["entry"]["date"] = json!("2024-03-01");
    let edited = book.call(request.clone());
    assert_eq!(edited["balance"], 150);
    assert_eq!(edited["net"], 0);
    assert_eq!(edited["entries"], json!([]));
    assert_eq!(edited["months"][0]["income"], 0);
    request["action"] = json!("delete");
    let deleted = book.call(request);
    assert_eq!(deleted["balance"], 0);
    assert_eq!(deleted["count"], 0);
}

#[test]
fn weekly_bars_clip_the_last_week_and_switch_after_six_weeks() {
    let book = Book::new();
    book.add("income", "salary", 25, "2024-02-29");
    book.add("expense", "bills", 20, "2024-03-01");
    let daily = book.range("2024-02-23", "2024-02-29");
    assert_eq!(daily["months"].as_array().unwrap().len(), 7);
    let weekly = book.range("2024-02-23", "2024-03-01");
    assert_eq!(
        weekly["months"],
        json!([
            {"month":"2024-02", "start":"2024-02-23", "end":"2024-02-29", "income":25, "expense":0},
            {"month":"2024-03", "start":"2024-03-01", "end":"2024-03-01", "income":0, "expense":20}
        ])
    );
    let six = book.range("2024-02-23", "2024-04-04");
    assert_eq!(six["months"].as_array().unwrap().len(), 6);
    assert_eq!(six["months"][5]["start"], "2024-03-29");
    assert_eq!(six["months"][5]["end"], "2024-04-04");
    let monthly = book.range("2024-02-23", "2024-04-05");
    assert_eq!(monthly["months"].as_array().unwrap().len(), 3);
    assert_eq!(monthly["months"][0]["start"], "2024-02-23");
    assert_eq!(monthly["months"][0]["end"], "2024-02-29");
    assert_eq!(monthly["months"][1]["start"], "2024-03-01");
    assert_eq!(monthly["months"][1]["end"], "2024-03-31");
    assert_eq!(monthly["months"][2]["start"], "2024-04-01");
    assert_eq!(monthly["months"][2]["end"], "2024-04-05");
}

#[test]
fn long_ranges_group_whole_months_inside_the_bounds() {
    let book = Book::new();
    let empty = book.range("1900-01-01", "2100-12-31");
    assert_eq!(empty["months"].as_array().unwrap().len(), 6);
    assert_eq!(empty["months"][0]["start"], "1900-01-01");
    assert_eq!(empty["months"][5]["end"], "2100-12-31");
    assert_eq!(empty["net"], 0);
    assert_eq!(empty["entries"], json!([]));
    book.add("income", "other", 200, "2025-11-10");
    book.add("expense", "other", 100, "2025-12-31");
    book.add("expense", "fun", 50, "2026-01-01");
    book.add("income", "other", 70, "2026-10-20");
    book.add("income", "bonus", 5000, "2026-10-21");
    let year = book.range("2025-11-11", "2026-10-20");
    assert_eq!(year["months"].as_array().unwrap().len(), 6);
    assert_eq!(year["months"][0]["start"], "2025-11-11");
    assert_eq!(year["months"][0]["end"], "2025-12-31");
    assert_eq!(year["months"][0]["income"], 0);
    assert_eq!(year["months"][0]["expense"], 100);
    assert_eq!(year["months"][1]["start"], "2026-01-01");
    assert_eq!(year["months"][1]["expense"], 50);
    assert_eq!(year["months"][5]["end"], "2026-10-20");
    assert_eq!(year["months"][5]["income"], 70);
    assert_eq!(year["net"], -80);
}

#[test]
fn invalid_range_rejected_before_any_write() {
    let book = Book::new();
    book.add("income", "other", 1, "2026-01-01");
    let original = fs::read(&book.0).unwrap();
    for mut filter in [
        json!({"start":"2026-01-01"}),
        json!({"end":"2026-01-01"}),
        json!({"start":"2026-01-02","end":"2026-01-01"}),
        json!({"start":"2025-02-29","end":"2026-01-01"}),
        json!({"start":"2025-01-01","end":"2026-04-31"}),
        json!({"start":"1899-12-31","end":"1900-01-01"}),
        json!({"start":"2026-01-01","end":"2101-01-01"}),
        json!({"start":"2026-1-1","end":"2026-01-02"}),
    ] {
        filter["action"] = json!("delete");
        filter["id"] = json!(1);
        let result = book.call(filter);
        assert_eq!(result["ok"], false);
        assert_eq!(fs::read(&book.0).unwrap(), original);
    }
}
