import 'dart:io';
import 'dart:isolate';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saku/chart.dart';
import 'package:saku/currency.dart';
import 'package:saku/device.dart';
import 'package:saku/editor.dart';
import 'package:saku/ledger.dart';
import 'package:saku/main.dart';
import 'package:saku/models.dart';
import 'package:saku/period.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final name = Platform.isWindows
      ? 'saku.dll'
      : Platform.isMacOS
      ? 'libsaku.dylib'
      : 'libsaku.so';
  final library = File('native/target/debug/$name').absolute;
  // Build the host library with cargo build --manifest-path native/Cargo.toml.
  final missingLibrary = !library.existsSync();
  late File ledger;

  setUpAll(() async {
    final font = FontLoader('PlusJakarta')
      ..addFont(rootBundle.load('assets/fonts/PlusJakartaSans.ttf'));
    await font.load();
  });

  setUp(() {
    final directory = Directory.systemTemp.createTempSync('saku-test-');
    ledger = File('${directory.path}/ledger.json');
    addTearDown(() {
      directory.deleteSync(recursive: true);
    });
  });

  Book call(Json request) => runLedger(library.path, ledger.path, request);
  Book read() => call({'action': 'view', 'month': '2026-12'});

  test('Penyimpanan dapat dibuka lagi dari isolate lain', () async {
    final lib = library.path;
    final path = ledger.path;
    final saved = await Isolate.run(
      () => runLedger(lib, path, {
        'action': 'add',
        'month': '2026-12',
        'entry': const Entry(
          kind: 'income',
          amount: 1000000,
          category: 'salary',
          date: '2026-12-03',
          note: 'Gaji 💼',
        ).toJson(),
      }),
    );
    final opened = await Isolate.run(
      () => runLedger(lib, path, {'action': 'view', 'month': '2026-12'}),
    );
    expect(saved.balance, 1000000);
    expect(opened.balance, saved.balance);
    expect(opened.entries.single.note, 'Gaji 💼');
  }, skip: missingLibrary);

  Future<void> launch(
    WidgetTester tester, {
    Preferences settings = const (language: 'id', currency: Currency.idr),
    Future<void> Function(Preferences)? onSettingsChanged,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      SakuApp(
        ledger: (request) async => call(request),
        today: DateTime(2026, 12, 14),
        initialSettings: settings,
        onSettingsChanged: onSettingsChanged,
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  final amount = find.byKey(const ValueKey('amount'));
  final note = find.byKey(const ValueKey('note'));

  Future<void> chooseLanguage(
    WidgetTester tester,
    String code, {
    Currency? currency,
  }) async {
    await tap(tester, find.byKey(const ValueKey('pick-language')));
    await tap(tester, find.byKey(ValueKey('language-$code')));
    if (currency != null) {
      await tap(tester, find.byKey(ValueKey('currency-${currency.code}')));
    }
    await tap(tester, find.byKey(const ValueKey('apply-settings')));
  }

  testWidgets(
    'Bahasa tersimpan dan pesan Rust mengikuti pilihan saat dibuka lagi',
    (tester) async {
      const files = MethodChannel('id.sakuku.saku/files');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      Map<Object?, Object?> stored = {};
      messenger.setMockMethodCallHandler(files, (call) async {
        if (call.method == 'readPreferences') return stored;
        if (call.method == 'savePreferences') {
          if (call.arguments['language'] == 'en') {
            throw PlatformException(code: 'writeFailed');
          }
          stored = call.arguments as Map<Object?, Object?>;
          return null;
        }
        throw MissingPluginException();
      });
      addTearDown(() => messenger.setMockMethodCallHandler(files, null));
      ledger.writeAsStringSync('{');
      await launch(
        tester,
        settings: await readPreferences(),
        onSettingsChanged: savePreferences,
      );
      expect(
        find.text('Data tidak dapat dibaca. File asli tetap disimpan.'),
        findsOneWidget,
      );
      await chooseLanguage(tester, 'ja', currency: Currency.idr);
      expect(stored, {'language': 'ja', 'currency': 'IDR'});
      await tester.pumpWidget(const SizedBox.shrink());
      await launch(
        tester,
        settings: await readPreferences(),
        onSettingsChanged: savePreferences,
      );
      expect(find.text('データを読み込めませんでした。元のファイルは保持されています。'), findsOneWidget);
      await chooseLanguage(tester, 'en');
      expect(find.text('設定を保存できませんでした。もう一度お試しください。'), findsOneWidget);
      expect(stored, {'language': 'ja', 'currency': 'IDR'});
      expect(ledger.readAsStringSync(), '{');
    },
    skip: missingLibrary,
  );

  void seedLunch() {
    call({
      'action': 'add',
      'month': '2026-12',
      'entry': const Entry(
        kind: 'expense',
        amount: 42000,
        category: 'food',
        date: '2026-12-13',
        note: 'Makan siang',
      ).toJson(),
    });
  }

  testWidgets(
    'Mata uang bawaan terpisah dan transaksi rupiah lama tetap utuh',
    (tester) async {
      seedLunch();
      final original = ledger.readAsStringSync();
      final saved = <Preferences>[];
      await launch(
        tester,
        onSettingsChanged: (settings) async => saved.add(settings),
      );
      tester.view.physicalSize = const Size(320, 620);
      await tester.pumpAndSettle();
      for (final (lang, iso, add, submit, input, displayed, stored) in [
        (
          'en',
          'USD',
          'Add transaction',
          'Save transaction',
          '1234.56',
          r'$1,234.56',
          123456,
        ),
        ('ja', 'JPY', '取引を追加', '取引を保存', '３５００', '¥3,500', 3500),
        ('zh', 'CNY', '添加交易', '保存交易', '０．０１', 'CN¥0.01', 1),
      ]) {
        await chooseLanguage(tester, lang);
        expect(saved.last.currency.code, iso);
        expect(find.text(iso), findsOneWidget);
        expect(find.text('Makan siang'), findsNothing);
        await tap(tester, find.byTooltip(add));
        await tester.enterText(amount, input);
        await tester.enterText(note, 'Item $iso');
        await tap(tester, find.text(submit));
        expect(find.text(displayed), findsOneWidget);
        final current = call({
          'action': 'view',
          'currency': iso,
          'month': '2026-12',
        });
        expect(current.entries.single.amount, stored);
        expect(current.balance, -stored);
        expect(current.categories.single.amount, stored);
        expect(current.months.last.expense, stored);
      }
      await chooseLanguage(tester, 'en');
      expect(find.text('Item USD'), findsOneWidget);
      expect(find.text('Item CNY'), findsNothing);
      await tap(tester, find.text('Item USD'));
      expect(tester.widget<TextField>(amount).controller!.text, '1,234.56');
      await tester.enterText(amount, '0.01');
      await tap(tester, find.text('Save changes'));
      await tap(tester, find.text('Dec'));
      final chart = find.byType(CashChart);
      expect(
        find.descendant(of: chart, matching: find.text(r'$0.01')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: chart, matching: find.text('0.01')),
        findsOneWidget,
      );
      await tap(tester, find.byTooltip('Hide amounts'));
      expect(find.textContaining('0.01'), findsNothing);
      await chooseLanguage(tester, 'id');
      expect(find.textContaining('42.000'), findsNothing);
      await tap(tester, find.byTooltip('Tampilkan nominal'));
      expect(find.text('Rp42.000'), findsOneWidget);
      expect(find.text('Makan siang'), findsOneWidget);
      expect(ledger.readAsStringSync(), original);
    },
    skip: missingLibrary,
  );

  testWidgets('Mengganti mata uang saja mempertahankan bahasa dan filter', (
    tester,
  ) async {
    seedLunch();
    await launch(tester);
    await tap(tester, find.byKey(const ValueKey('pick-period')));
    await tap(tester, find.text('Rentang tanggal'));
    await tap(tester, find.text('7 hari terakhir'));
    await tap(tester, find.text('Terapkan'));
    await tap(tester, find.byKey(const ValueKey('pick-language')));
    await tap(tester, find.byKey(const ValueKey('currency-USD')));
    await tap(tester, find.byKey(const ValueKey('apply-settings')));
    expect(find.text('8–14 Des 2026'), findsOneWidget);
    expect(find.text('Makan siang'), findsNothing);
    await tap(tester, find.byTooltip('Tambah transaksi'));
    await tester.enterText(amount, '12,45');
    await tap(tester, find.text('Simpan transaksi'));
    expect(find.text(r'$12,45'), findsOneWidget);
    await tap(tester, find.byKey(const ValueKey('pick-language')));
    await tap(tester, find.byKey(const ValueKey('currency-IDR')));
    await tap(tester, find.byTooltip('Tutup'));
    expect(find.text(r'$12,45'), findsOneWidget);
    expect(read().entries.single.amount, 42000);
  }, skip: missingLibrary);

  testWidgets(
    'Ganti bahasa di layar kecil tanpa mengubah catatan dan nominal',
    (tester) async {
      seedLunch();
      final changes = <String>[];
      await launch(
        tester,
        onSettingsChanged: (settings) async => changes.add(settings.language),
      );
      tester.view.physicalSize = const Size(320, 620);
      await tester.pumpAndSettle();
      for (final (code, home, history, add, category, month) in [
        ('en', 'Home', 'History', 'Add transaction', 'Food', 'December 2026'),
        ('ja', 'ホーム', '履歴', '取引を追加', '食費', '2026年12月'),
        ('zh', '首页', '记录', '添加交易', '餐饮', '2026年12月'),
        (
          'id',
          'Beranda',
          'Riwayat',
          'Tambah transaksi',
          'Makanan',
          'Desember 2026',
        ),
      ]) {
        await chooseLanguage(tester, code, currency: Currency.idr);
        expect(find.text(home), findsOneWidget);
        expect(find.text(month), findsOneWidget);
        expect(
          find.text(code == 'id' ? 'Rp42.000' : 'Rp42,000'),
          findsOneWidget,
        );
        expect(find.text('Makan siang'), findsOneWidget);
        expect(find.textContaining(category), findsWidgets);

        await tap(tester, find.byKey(const ValueKey('pick-period')));
        final picker = tester.element(find.byType(PeriodPicker));
        expect(Localizations.localeOf(picker).languageCode, code);
        if (code != 'id') expect(find.text('Rentang tanggal'), findsNothing);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();

        await tap(tester, find.text(history));
        await tester.enterText(find.byType(TextField), 'xyz');
        await tester.pumpAndSettle();
        expect(find.text('Makan siang'), findsNothing);
        await tester.enterText(find.byType(TextField), category.toUpperCase());
        await tester.pumpAndSettle();
        expect(find.text('Makan siang'), findsOneWidget);
        await tap(tester, find.text(home));

        await tap(tester, find.byTooltip(add));
        expect(find.text(add), findsOneWidget);
        expect(find.text(category), findsOneWidget);
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
      }
      expect(changes, ['en', 'ja', 'zh', 'id']);
      final entry = read().entries.single;
      expect(entry.amount, 42000);
      expect(entry.category, 'food');
      expect(entry.note, 'Makan siang');
    },
    skip: missingLibrary,
  );

  testWidgets('Kalender Jepang dan grafik Mandarin memakai periode yang sama', (
    tester,
  ) async {
    seedLunch();
    await launch(tester, settings: (language: 'ja', currency: Currency.idr));
    await tap(tester, find.byKey(const ValueKey('pick-period')));
    await tap(tester, find.text('期間指定'));
    await tap(tester, find.text('過去7日間'));
    await tap(tester, find.byKey(const ValueKey('range-start')));
    final calendar = tester.element(find.byType(CalendarDatePicker));
    expect(Localizations.localeOf(calendar).languageCode, 'ja');
    await tap(tester, find.text('選択'));
    expect(find.text('7日間'), findsOneWidget);
    await tap(tester, find.text('適用'));
    expect(find.text('2026年12月8日〜14日'), findsOneWidget);
    await tap(tester, find.text('履歴'));
    await chooseLanguage(tester, 'zh', currency: Currency.idr);
    expect(find.text('2026年12月8日至14日'), findsOneWidget);
    expect(find.text('Makan siang'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget);
    await tap(tester, find.text('首页'));
    expect(find.text('按日'), findsOneWidget);
    expect(find.text('现金流'), findsOneWidget);
    expect(find.text('Rp42,000'), findsOneWidget);
  }, skip: missingLibrary);

  testWidgets('Input dan edit rupiah, grafik, serta rentang bahasa Inggris', (
    tester,
  ) async {
    await launch(tester, settings: (language: 'en', currency: Currency.idr));
    expect(find.text('December 2026'), findsOneWidget);
    await tap(tester, find.byTooltip('Add transaction'));
    expect(find.text('Income'), findsOneWidget);
    expect(find.text('Expenses'), findsOneWidget);
    await tester.enterText(amount, '123456');
    expect(tester.widget<TextField>(amount).controller!.text, '123,456');
    await tester.enterText(note, 'Kopi sore');
    await tap(tester, find.text('Save transaction'));
    expect(read().expense, 123456);
    expect(find.text('Rp123,456'), findsOneWidget);

    await tap(tester, find.text('History'));
    await tester.enterText(find.byType(TextField), 'sOrE');
    await tester.pumpAndSettle();
    await tap(tester, find.text('Kopi sore'));
    expect(find.text('Edit transaction'), findsOneWidget);
    expect(tester.widget<TextField>(amount).controller!.text, '123,456');
    await tester.enterText(amount, '34500');
    await tap(tester, find.text('Save changes'));
    expect(read().entries.single.amount, 34500);
    await tap(tester, find.text('Home'));
    await tap(tester, find.text('6 months'));
    await tap(tester, find.text('Categories'));
    expect(
      find.descendant(of: find.byType(CashChart), matching: find.text('Food')),
      findsOneWidget,
    );

    await tap(tester, find.byKey(const ValueKey('pick-period')));
    expect(find.text('Monthly'), findsOneWidget);
    await tap(tester, find.text('Date range'));
    await tap(tester, find.text('7 days'));
    await tap(tester, find.text('Apply'));
    expect(find.text('Kopi sore'), findsOneWidget);
    await chooseLanguage(tester, 'id');
    expect(find.text('8–14 Des 2026'), findsOneWidget);
    expect(find.text('Rp34.500'), findsWidgets);
  }, skip: missingLibrary);

  test(
    'Format rupiah menjaga nilai saat mengetik, menempel, dan menghapus',
    () {
      final formatter = MoneyFormatter();
      TextEditingValue edit(TextEditingValue old, String value) =>
          formatter.formatEditUpdate(
            old,
            TextEditingValue(
              text: value,
              selection: TextSelection.collapsed(offset: value.length),
            ),
          );
      var field = TextEditingValue.empty;
      for (final digit in '1750000'.split('')) {
        field = edit(field, field.text + digit);
      }
      expect(field.text, '1.750.000');
      expect(edit(field, '-2000'), field);
      expect(edit(field, '12,50'), field);
      expect(edit(field, '18.50'), field);
      expect(edit(field, 'Rp 37.500').text, '37.500');
      expect(edit(field, '３７．５００').text, '37.500');
      final cjk = MoneyFormatter(separator: ',');
      expect(
        cjk
            .formatEditUpdate(
              TextEditingValue.empty,
              const TextEditingValue(text: '１２３，４５６'),
            )
            .text,
        '123,456',
      );
      expect(
        cjk
            .formatEditUpdate(
              TextEditingValue.empty,
              const TextEditingValue(text: '１２．５０'),
            )
            .text,
        isEmpty,
      );
      expect(edit(field, '1.750.00').text, '175.000');
      expect(
        edit(TextEditingValue.empty, '1000000000000').text,
        '1000000000000',
      );
    },
  );

  testWidgets('Bulan berbeda, pencarian, dan saldo lintas bulan', (
    tester,
  ) async {
    for (final (date, note, amount) in [
      ('2026-11-20', 'Taksi', 40000),
      ('2026-12-01', 'Kereta', 20000),
      ('2026-12-02', 'Bus', 5000),
    ]) {
      call({
        'month': '2026-12',
        'action': 'add',
        'entry': Entry(
          kind: 'expense',
          amount: amount,
          date: date,
          category: 'transport',
          note: note,
        ).toJson(),
      });
    }
    await launch(tester);
    expect(find.text('−Rp65.000'), findsOneWidget);
    expect(find.text('Rp25.000'), findsOneWidget);
    await tap(tester, find.text('Desember 2026'));
    await tap(tester, find.text('November'));
    expect(find.text('−Rp65.000'), findsOneWidget);
    expect(find.text('Rp40.000'), findsOneWidget);
    expect(find.text('Taksi'), findsOneWidget);
    await tap(tester, find.text('November 2026'));
    await tap(tester, find.text('Bulan ini'));
    await tap(tester, find.text('Lihat semua'));
    await tester.enterText(find.byType(TextField), 'kerE');
    await tester.pumpAndSettle();
    expect(find.text('Kereta'), findsOneWidget);
    expect(find.text('Bus'), findsNothing);
    await tap(tester, find.byTooltip('Hapus pencarian'));
    await tap(tester, find.text('Pemasukan'));
    expect(find.text('Transaksi tidak ditemukan'), findsOneWidget);
    await tap(tester, find.text('Atur ulang filter'));
    expect(find.text('Bus'), findsOneWidget);
  }, skip: missingLibrary);

  Future<void> openRange(WidgetTester tester) async {
    for (final (day, category, amount, note) in [
      ('07', 'bonus', 1000000, 'Bonus proyek'),
      ('08', 'salary', 5000000, 'Gaji desain'),
      ('14', 'bills', 325000, 'Internet'),
      ('15', 'shopping', 75000, 'Baju baru'),
    ]) {
      call({
        'action': 'add',
        'month': '2026-12',
        'entry': Entry(
          kind: category == 'salary' || category == 'bonus'
              ? 'income'
              : 'expense',
          category: category,
          amount: amount,
          date: '2026-12-$day',
          note: note,
        ).toJson(),
      });
    }
    await launch(tester);
    await tap(tester, find.text('Desember 2026'));
    await tap(tester, find.text('Rentang tanggal'));
  }

  testWidgets('Tujuh hari mencakup kedua batas, lalu kembali ke bulanan', (
    tester,
  ) async {
    await openRange(tester);
    await tap(tester, find.text('7 hari terakhir'));
    await tap(tester, find.text('Terapkan'));
    expect(find.text('8–14 Des 2026'), findsOneWidget);
    expect(find.text('Selisih periode'), findsOneWidget);
    expect(find.text('Harian'), findsOneWidget);
    expect(find.text('Rp5.000.000'), findsOneWidget);
    expect(find.text('Rp325.000'), findsOneWidget);
    expect(find.text('Rp4.675.000'), findsOneWidget);

    await tap(tester, find.text('Riwayat'));
    expect(find.text('Bonus proyek'), findsNothing);
    expect(find.text('Gaji desain'), findsOneWidget);
    expect(find.text('Internet'), findsOneWidget);
    expect(find.text('Baju baru'), findsNothing);

    await tap(tester, find.text('Beranda'));
    await tap(tester, find.text('8–14 Des 2026'));
    await tap(tester, find.text('Bulanan'));
    await tap(tester, find.text('Bulan ini'));
    expect(find.text('Desember 2026'), findsOneWidget);
    expect(find.text('6 bulan'), findsOneWidget);
    expect(find.text('Rp5.600.000'), findsOneWidget);
  }, skip: missingLibrary);

  testWidgets('Tanggal awal dan akhir pilihan tetap aktif setelah edit', (
    tester,
  ) async {
    await openRange(tester);
    for (final (key, day) in [('range-start', '7'), ('range-end', '10')]) {
      await tap(tester, find.byKey(ValueKey(key)));
      await tester.tap(find.text(day).hitTestable().last);
      await tester.pumpAndSettle();
      await tap(tester, find.text('Pilih'));
    }
    await tap(tester, find.text('Terapkan'));
    expect(find.text('7–10 Des 2026'), findsOneWidget);
    expect(find.text('Bonus proyek'), findsOneWidget);
    expect(find.text('Internet'), findsNothing);
    await tap(tester, find.text('Gaji desain'));
    await tester.enterText(amount, '4000000');
    await tap(tester, find.text('Simpan perubahan'));
    expect(find.text('7–10 Des 2026'), findsOneWidget);
    expect(find.text('Rp5.000.000'), findsNWidgets(2));
    expect(read().balance, 4600000);
  }, skip: missingLibrary);

  testWidgets('Tolak rentang terbalik dan tampilkan kategori untuk satu hari', (
    tester,
  ) async {
    await openRange(tester);
    await tap(tester, find.byKey(const ValueKey('range-start')));
    await tester.tap(find.text('18').hitTestable().last);
    await tester.pumpAndSettle();
    await tap(tester, find.text('Pilih'));
    expect(find.textContaining('Tanggal akhir tidak boleh'), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Terapkan'))
          .onPressed,
      isNull,
    );
    await tap(tester, find.text('Hari ini'));
    await tap(tester, find.text('Terapkan'));
    expect(find.text('14 Des 2026'), findsOneWidget);
    expect(find.text('Internet'), findsOneWidget);
    expect(find.text('Gaji desain'), findsNothing);
    await tap(tester, find.text('Harian'));
    await tap(tester, find.text('Kategori'));
    final chart = find.byType(CashChart);
    expect(
      find.descendant(of: chart, matching: find.text('Tagihan')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: chart, matching: find.text('Belanja')),
      findsNothing,
    );
    expect(
      find.descendant(of: chart, matching: find.text('100%')),
      findsOneWidget,
    );
  }, skip: missingLibrary);

  testWidgets('Rentang lintas tahun di layar kecil dari Riwayat', (
    tester,
  ) async {
    for (final day in [
      '2026-12-26',
      '2026-12-31',
      '2027-01-01',
      '2027-01-03',
    ]) {
      call({
        'action': 'add',
        'month': '2027-01',
        'entry': Entry(
          kind: 'income',
          category: 'bonus',
          amount: 20000,
          date: day,
          note: day,
        ).toJson(),
      });
    }
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 620);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      SakuApp(
        ledger: (request) async => call(request),
        today: DateTime(2027, 1, 2),
      ),
    );
    await tester.pumpAndSettle();
    await tap(tester, find.text('Riwayat'));
    await tap(tester, find.byKey(const ValueKey('pick-period')));
    await tap(tester, find.text('Rentang tanggal'));
    await tap(tester, find.text('7 hari terakhir'));
    await tap(tester, find.text('Terapkan'));
    expect(find.text('27 Des 2026 – 2 Jan 2027'), findsOneWidget);
    expect(find.text('2026-12-26'), findsNothing);
    expect(find.text('2026-12-31'), findsOneWidget);
    expect(find.text('2027-01-01'), findsOneWidget);
    expect(find.text('2027-01-03'), findsNothing);
    await tap(tester, find.text('Beranda'));
    expect(find.text('Rp40.000'), findsNWidgets(2));
    expect(find.text('Harian'), findsOneWidget);
    await tap(tester, find.text('31\nDes\n2026'));
    expect(find.text('31 Des 2026'), findsOneWidget);
  }, skip: missingLibrary);

  testWidgets('Layar kecil dan penolakan nominal salah', (tester) async {
    await launch(tester);
    tester.view.physicalSize = const Size(320, 620);
    await tester.pumpAndSettle();
    await tap(tester, find.byTooltip('Tambah transaksi'));
    await tap(tester, find.text('Simpan transaksi'));
    expect(find.textContaining('lebih dari Rp0'), findsOneWidget);
    await tester.enterText(amount, '1234567890123');
    await tap(tester, find.text('Simpan transaksi'));
    expect(find.textContaining('Nominal maksimal'), findsOneWidget);
    expect(read().count, 0);
    await tester.enterText(amount, '80000');
    await tap(tester, find.text('Belanja'));
    await tap(tester, find.text('Simpan transaksi'));
    expect(read().entries.single.category, 'shopping');
    expect(read().expense, 80000);
  }, skip: missingLibrary);

  testWidgets('Catat, ubah, dan hapus transaksi dari riwayat', (tester) async {
    await launch(tester);
    expect(find.text('Arus kas'), findsOneWidget);
    expect(find.text('Transaksi terbaru'), findsOneWidget);
    expect(read().count, 0);

    await tap(tester, find.byTooltip('Tambah transaksi'));
    await tap(tester, find.text('Pemasukan').last);
    await tester.enterText(amount, '5000000');
    await tester.enterText(note, 'Gaji Desember');
    await tap(tester, find.text('Simpan transaksi'));
    expect(read().income, 5000000);

    await tap(tester, find.byTooltip('Tambah transaksi'));
    await tester.enterText(amount, '35000');
    await tester.enterText(note, 'Nasi goreng');
    await tap(tester, find.text('Simpan transaksi'));
    expect(read().balance, 4965000);
    expect(find.textContaining('4.965.000', findRichText: true), findsWidgets);

    await tap(tester, find.text('Riwayat'));
    await tap(tester, find.text('Nasi goreng'));
    await tester.enterText(amount, '40000');
    await tap(tester, find.text('Simpan perubahan'));
    expect(read().count, 2);
    expect(read().expense, 40000);

    await tap(tester, find.text('Nasi goreng'));
    await tap(tester, find.byTooltip('Hapus transaksi'));
    await tap(tester, find.text('Hapus'));
    expect(read().balance, 5000000);
    expect(read().entries.single.note, 'Gaji Desember');
    expect(find.text('Nasi goreng'), findsNothing);
  }, skip: missingLibrary);

  testWidgets('Rincian grafik dan penyembunyian nominal', (tester) async {
    seedLunch();
    await launch(tester);
    Finder chartText(String label) =>
        find.descendant(of: find.byType(CashChart), matching: find.text(label));

    await tap(tester, chartText('Des'));
    expect(chartText('Desember 2026'), findsOneWidget);
    expect(chartText('Rp42.000'), findsOneWidget);
    await tap(tester, chartText('6 bulan'));
    await tap(tester, find.text('Kategori'));
    expect(chartText('Makanan'), findsOneWidget);
    expect(chartText('100%'), findsOneWidget);

    await tap(tester, find.byTooltip('Sembunyikan nominal'));
    expect(find.textContaining('42.000', findRichText: true), findsNothing);
    expect(chartText('100%'), findsNothing);
    await tap(tester, find.byTooltip('Tampilkan nominal'));
    expect(chartText('Rp42.000'), findsWidgets);
  }, skip: missingLibrary);
}
