use crate::period::{Date, Period};
use crate::Result;
use serde::{Deserialize, Serialize};
use std::collections::BTreeMap;

const OVERFLOW: &str = "Total transaksi terlalu besar.";
const MISSING: &str = "Transaksi tidak ditemukan.";

#[derive(Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum Action {
    View,
    Add,
    Edit,
    Delete,
}

#[derive(Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
enum Kind {
    Income,
    Expense,
}

#[derive(Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Entry {
    #[serde(default)]
    id: i64,
    kind: Kind,
    amount: i64,
    date: String,
    category: String,
    #[serde(default)]
    note: String,
}

impl Entry {
    fn validate(&self) -> Result<()> {
        if !(1..=999_999_999_999).contains(&self.amount) {
            return Err("Nominal harus antara Rp1 dan Rp999.999.999.999.");
        }
        if self.note.chars().count() > 100 {
            return Err("Catatan maksimal 100 karakter.");
        }
        let category = self.category.as_str();
        let valid_category = match self.kind {
            Kind::Income => matches!(
                category,
                "salary" | "bonus" | "business" | "investment" | "other"
            ),
            Kind::Expense => matches!(
                category,
                "food"
                    | "transport"
                    | "shopping"
                    | "bills"
                    | "health"
                    | "fun"
                    | "education"
                    | "other"
            ),
        };
        if !valid_category {
            return Err("Kategori tidak sesuai dengan jenis transaksi.");
        }
        Date::parse(&self.date)?;
        Ok(())
    }
}

#[derive(Serialize, Deserialize)]
#[serde(deny_unknown_fields)]
pub struct Ledger {
    version: u8,
    next_id: i64,
    entries: Vec<Entry>,
}

impl Ledger {
    pub fn empty() -> Self {
        Self {
            version: 1,
            next_id: 1,
            entries: Vec::new(),
        }
    }

    pub fn validate(&self) -> Result<()> {
        if self.version != 1 {
            return Err("Versi data belum didukung.");
        }
        // Entries stay in creation order on disk, even when dates are edited.
        let mut last_id = 0;
        for entry in &self.entries {
            if entry.id <= last_id || entry.validate().is_err() {
                return Err("Data tersimpan tidak valid. File asli tetap disimpan.");
            }
            last_id = entry.id;
        }
        if self.next_id <= last_id {
            return Err("Nomor transaksi tersimpan tidak valid.");
        }
        Ok(())
    }

    pub fn apply(&mut self, action: Action, id: Option<i64>, entry: Option<Entry>) -> Result<bool> {
        match action {
            Action::View => return Ok(false),
            Action::Delete => {
                let index = self.index(id)?;
                self.entries.remove(index);
            }
            Action::Add | Action::Edit => {
                let mut entry = entry.ok_or("Data transaksi belum lengkap.")?;
                entry.validate()?;
                entry.note = entry.note.trim().to_owned();
                if matches!(action, Action::Add) {
                    entry.id = self.next_id;
                    self.next_id = self.next_id.checked_add(1).ok_or(OVERFLOW)?;
                    self.entries.push(entry);
                } else {
                    let index = self.index(id)?;
                    entry.id = self.entries[index].id;
                    self.entries[index] = entry;
                }
            }
        }
        Ok(true)
    }

    fn index(&self, id: Option<i64>) -> Result<usize> {
        let id = id.ok_or(MISSING)?;
        self.entries
            .binary_search_by_key(&id, |entry| entry.id)
            .map_err(|_| MISSING)
    }

    pub fn summary(&self, mut period: Period) -> Result<Summary<'_>> {
        let mut entries = Vec::new();
        let mut categories = BTreeMap::new();
        let (mut income, mut expense) = (0_i64, 0_i64);
        for entry in &self.entries {
            // Both lifetime sums are nonnegative, so all subsets also fit i64.
            let (received, spent) = match entry.kind {
                Kind::Income => (entry.amount, 0),
                Kind::Expense => (0, entry.amount),
            };
            income = income.checked_add(received).ok_or(OVERFLOW)?;
            expense = expense.checked_add(spent).ok_or(OVERFLOW)?;
            if period.record(&entry.date, received, spent) {
                entries.push(entry);
                if matches!(entry.kind, Kind::Expense) {
                    *categories.entry(entry.category.as_str()).or_insert(0_i64) += entry.amount;
                }
            }
        }
        entries.sort_unstable_by(|a, b| b.date.cmp(&a.date).then(b.id.cmp(&a.id)));
        let mut categories: Vec<_> = categories
            .into_iter()
            .map(|(category, amount)| Category { category, amount })
            .collect();
        categories.sort_by_key(|item| std::cmp::Reverse(item.amount));
        Ok(Summary {
            ok: true,
            balance: income - expense,
            net: period.income - period.expense,
            count: self.entries.len(),
            entries,
            period,
            categories,
        })
    }
}

#[derive(Serialize)]
pub struct Summary<'a> {
    ok: bool,
    balance: i64,
    net: i64,
    count: usize,
    entries: Vec<&'a Entry>,
    #[serde(flatten)]
    period: Period,
    categories: Vec<Category<'a>>,
}

#[derive(Serialize)]
struct Category<'a> {
    category: &'a str,
    amount: i64,
}
