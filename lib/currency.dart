import 'package:flutter/widgets.dart';

import 'design.dart';

const maxMinorUnits = 999999999999;

typedef Preferences = ({String language, Currency currency});

String groupingFor(String language) => language == 'id' ? '.' : ',';

enum Currency {
  idr('id', 'Rp', 0),
  usd('en', r'$', 2),
  jpy('ja', '¥', 0),
  cny('zh', 'CN¥', 2);

  const Currency(this.language, this.symbol, this.digits);
  final String language;
  final String symbol;
  final int digits;

  String get code => name.toUpperCase();
  int get scale => digits == 0 ? 1 : 100;

  static Currency forLanguage(String language) =>
      values.firstWhere((item) => item.language == language, orElse: () => idr);

  static Currency of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<CurrencyScope>()!.currency;

  // The ledger contains exact minor units. Never round an entry through double.
  String amount(int minorUnits, String groupSeparator) {
    final n = minorUnits.abs();
    final whole = thousands(n ~/ scale, separator: groupSeparator);
    if (digits == 0) return whole;
    final decimal = groupSeparator == '.' ? ',' : '.';
    final fraction = (n % scale).toString().padLeft(digits, '0');
    return '$whole$decimal$fraction';
  }

  String format(int minorUnits, String groupSeparator) =>
      '${minorUnits.isNegative ? '−' : ''}$symbol${amount(minorUnits, groupSeparator)}';
}

class CurrencyScope extends InheritedWidget {
  const CurrencyScope({
    super.key,
    required this.currency,
    required super.child,
  });
  final Currency currency;

  @override
  bool updateShouldNotify(CurrencyScope oldWidget) =>
      currency != oldWidget.currency;
}

extension DisplayMoney on BuildContext {
  Currency get currency => Currency.of(this);
  String money(int minorUnits) => currency.format(
    minorUnits,
    groupingFor(Localizations.localeOf(this).languageCode),
  );
  String get maskedMoney => '${currency.symbol} ••••••';
}
