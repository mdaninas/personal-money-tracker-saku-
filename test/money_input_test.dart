import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saku/currency.dart';
import 'package:saku/editor.dart';

TextEditingValue _field(String text, [int? cursor]) => TextEditingValue(
  text: text,
  selection: TextSelection.collapsed(offset: cursor ?? text.length),
);

void main() {
  final dollars = MoneyFormatter(currency: Currency.usd, separator: ',');
  final yuan = MoneyFormatter(currency: Currency.cny, separator: ',');
  final yen = MoneyFormatter(currency: Currency.jpy, separator: ',');

  test(
    'Nilai dalam satuan terkecil tetap persis setelah ditampilkan dan diedit',
    () {
      for (final currency in Currency.values) {
        for (final separator in [',', '.']) {
          final money = MoneyFormatter(
            currency: currency,
            separator: separator,
          );
          for (final value in [1, 9, 10, 29, 100, 150020, maxMinorUnits]) {
            final pasted = money.formatEditUpdate(
              TextEditingValue.empty,
              _field(currency.format(value, separator)),
            );
            expect(pasted.text, currency.amount(value, separator));
            expect(money.minorUnits(pasted.text), value);
          }
        }
      }
    },
  );

  test('Desimal dapat diketik bertahap dan kursor tetap di posisi edit', () {
    var field = TextEditingValue.empty;
    for (final key in '1234.05'.split('')) {
      field = dollars.formatEditUpdate(field, _field(field.text + key));
      expect(field.selection.extentOffset, field.text.length);
    }
    expect(field.text, '1,234.05');
    expect(dollars.minorUnits(field.text), 123405);
    final inserted = dollars.formatEditUpdate(
      _field(field.text, 4),
      _field('1,2394.05', 5),
    );
    expect(inserted.text, '12,394.05');
    expect(inserted.selection.extentOffset, 5);
    final half = dollars.formatEditUpdate(TextEditingValue.empty, _field('.5'));
    expect(half.text, '0.5');
    expect(dollars.minorUnits(half.text), 50);
    expect(dollars.minorUnits('9,999,999,999.99'), maxMinorUnits);
    expect(dollars.minorUnits('10,000,000,000.00'), maxMinorUnits + 1);
  });

  test('Input lebar penuh, kode mata uang, dan pemisah lokal', () {
    expect(
      yuan.formatEditUpdate(TextEditingValue.empty, _field('￥１，０２０．０５')).text,
      '1,020.05',
    );
    expect(
      yen.formatEditUpdate(TextEditingValue.empty, _field('JPY 3,500')).text,
      '3,500',
    );
    final local = MoneyFormatter(currency: Currency.usd);
    expect(local.minorUnits('1.234,56'), 123456);
    expect(local.minorUnits('0,1'), 10);
  });

  test('Tolak pengelompokan salah, pecahan berlebih, dan simbol lain', () {
    final original = _field('10.20');
    for (final invalid in ['1,23', '1.234', '1.2.3', '12.3,456', '¥42', '-5']) {
      expect(dollars.formatEditUpdate(original, _field(invalid)), original);
    }
    expect(
      yen.formatEditUpdate(TextEditingValue.empty, _field('12.50')).text,
      isEmpty,
    );
    expect(yuan.minorUnits('0.001'), isNull);
  });
}
