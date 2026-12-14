use crate::Result;
use serde::Serialize;

const BAD_DATE: &str = "Tanggal tidak valid.";

// Month indices make windows that cross calendar years straightforward.
#[derive(Clone, Copy, PartialEq, Eq, PartialOrd, Ord)]
struct Month(i32);

impl Month {
    fn parse(text: &str) -> Option<Self> {
        if text.len() != 7 || text.as_bytes()[4] != b'-' {
            return None;
        }
        let year = digits(text.get(..4)?)?;
        let month = digits(text.get(5..)?)?;
        if !(1900..=2100).contains(&year) || !(1..=12).contains(&month) {
            return None;
        }
        Some(Self(year * 12 + month - 1))
    }

    fn iso(self) -> String {
        format!("{:04}-{:02}", self.0 / 12, self.0 % 12 + 1)
    }

    fn days(self) -> i32 {
        let year = self.0 / 12;
        let leap = year % 4 == 0 && (year % 100 != 0 || year % 400 == 0);
        match self.0 % 12 + 1 {
            2 if leap => 29,
            2 => 28,
            4 | 6 | 9 | 11 => 30,
            _ => 31,
        }
    }
}

fn digits(text: &str) -> Option<i32> {
    if !text.bytes().all(|b| b.is_ascii_digit()) {
        return None;
    }
    text.parse().ok()
}

#[derive(Clone, Copy, PartialEq, Eq, PartialOrd, Ord)]
pub struct Date {
    month: Month,
    day: i32,
}

impl Date {
    pub fn parse(text: &str) -> Result<Self> {
        if text.len() != 10 || text.as_bytes()[7] != b'-' {
            return Err(BAD_DATE);
        }
        let month = text.get(..7).and_then(Month::parse).ok_or(BAD_DATE)?;
        let day = text.get(8..).and_then(digits).ok_or(BAD_DATE)?;
        if !(1..=month.days()).contains(&day) {
            return Err(BAD_DATE);
        }
        Ok(Self { month, day })
    }

    fn iso(self) -> String {
        format!("{}-{:02}", self.month.iso(), self.day)
    }

    fn plus_days(mut self, days: i32) -> Self {
        self.day += days;
        while self.day > self.month.days() {
            self.day -= self.month.days();
            self.month.0 += 1;
        }
        self
    }
}

#[derive(Serialize, Default)]
pub struct Period {
    start: Option<String>,
    end: Option<String>,
    pub income: i64,
    pub expense: i64,
    months: Vec<Totals>,
}

#[derive(Serialize, Default)]
struct Totals {
    month: String,
    #[serde(skip_serializing_if = "Option::is_none")]
    start: Option<String>,
    #[serde(skip_serializing_if = "Option::is_none")]
    end: Option<String>,
    income: i64,
    expense: i64,
}

impl Totals {
    fn contains(&self, date: &str) -> bool {
        // Entry validation guarantees fixed-width ISO values in chronological order.
        match (&self.start, &self.end) {
            (Some(start), Some(end)) => start.as_str() <= date && date <= end.as_str(),
            _ => self.month == &date[..7],
        }
    }
}

impl Period {
    pub fn new(month: &str, start: Option<String>, end: Option<String>) -> Result<Self> {
        let selected = Month::parse(month).ok_or("Bulan tidak valid.")?;
        let months = match (&start, &end) {
            (None, None) => (selected.0 - 5..=selected.0)
                .map(|index| Totals {
                    month: Month(index).iso(),
                    ..Totals::default()
                })
                .collect(),
            (Some(from), Some(to)) => {
                let first = Date::parse(from)?;
                let last = Date::parse(to)?;
                if first > last {
                    return Err("Tanggal awal harus sebelum atau sama dengan tanggal akhir.");
                }
                Self::intervals(first, last)
            }
            _ => return Err("Pilih tanggal awal dan akhir."),
        };
        Ok(Self {
            start,
            end,
            months,
            ..Self::default()
        })
    }

    fn intervals(first: Date, last: Date) -> Vec<Totals> {
        // Daily for up to a week, weekly for up to six weeks. Longer windows
        // follow calendar months, grouped into at most six intervals.
        let month_count = last.month.0 - first.month.0 + 1;
        let group_size = (month_count + 5) / 6;
        let daily = last < first.plus_days(7);
        let weekly = last < first.plus_days(42);
        let mut spans = Vec::new();
        let mut start = first;
        while start <= last {
            let end = if daily {
                start
            } else if weekly {
                start.plus_days(6)
            } else {
                let month = Month(start.month.0 + group_size - 1);
                Date {
                    month,
                    day: month.days(),
                }
            }
            .min(last);
            spans.push(Totals {
                month: end.month.iso(),
                start: Some(start.iso()),
                end: Some(end.iso()),
                ..Totals::default()
            });
            start = end.plus_days(1);
        }
        spans
    }

    /// Update the chart and return whether this entry belongs in the period's list.
    pub fn record(&mut self, date: &str, income: i64, expense: i64) -> bool {
        let Some(index) = self.months.iter().position(|item| item.contains(date)) else {
            return false;
        };
        self.months[index].income += income;
        self.months[index].expense += expense;
        // In monthly mode only the final bar is selected. A custom range selects all bars.
        if self.start.is_none() && index + 1 != self.months.len() {
            return false;
        }
        self.income += income;
        self.expense += expense;
        true
    }
}
