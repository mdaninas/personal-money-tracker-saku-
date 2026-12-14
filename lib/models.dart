typedef Json = Map<String, dynamic>;

// Dates are ISO calendar days, never instants in UTC.
typedef Period = ({String month, String? start, String? end});

Period monthly(String month) => (month: month, start: null, end: null);
Period dateRange(String start, String end) =>
    (month: end.substring(0, 7), start: start, end: end);

extension PeriodFilter on Period {
  bool get isRange => start != null;

  bool contains(String date) => isRange
      ? date.compareTo(start!) >= 0 && date.compareTo(end!) <= 0
      : date.startsWith(month);

  Json toJson() => {
    'month': month,
    if (isRange) 'start': start,
    if (isRange) 'end': end,
  };
}

class Entry {
  const Entry({
    this.id,
    required this.kind,
    required this.amount,
    required this.date,
    required this.category,
    this.note = '',
  });

  final int? id;
  final String kind;
  final int amount;
  final String date;
  final String category;
  final String note;

  bool get isIncome => kind == 'income';

  Entry.fromJson(Json item)
    : id = item['id'],
      kind = item['kind'],
      amount = item['amount'],
      date = item['date'],
      category = item['category'],
      note = item['note'];

  Json toJson() => {
    'kind': kind,
    'amount': amount,
    'date': date,
    'category': category,
    'note': note,
  };
}

class MonthTotal {
  final String month;
  final String? start;
  final String? end;
  final int income;
  final int expense;
  MonthTotal.fromJson(Json item)
    : month = item['month'],
      start = item['start'],
      end = item['end'],
      income = item['income'],
      expense = item['expense'];
}

class CategoryTotal {
  final String category;
  final int amount;
  CategoryTotal.fromJson(Json item)
    : category = item['category'],
      amount = item['amount'];
}

class Book {
  final int balance;
  final int net;
  final Period period;
  final int income;
  final int expense;
  final int count;
  final List<Entry> entries;
  final List<MonthTotal> months;
  final List<CategoryTotal> categories;

  Book.fromJson(Json data)
    : balance = data['balance'],
      net = data['net'],
      period = data['start'] == null
          ? monthly(data['months'].last['month'])
          : dateRange(data['start'], data['end']),
      income = data['income'],
      expense = data['expense'],
      count = data['count'],
      entries = [for (final item in data['entries']) Entry.fromJson(item)],
      months = [for (final item in data['months']) MonthTotal.fromJson(item)],
      categories = [
        for (final item in data['categories']) CategoryTotal.fromJson(item),
      ];
}

class LedgerError implements Exception {
  const LedgerError(this.message);
  final String message;
}

typedef Ledger = Future<Book> Function(Json request);
