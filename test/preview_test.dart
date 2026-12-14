// Run with flutter test --dart-define=SAKU_PREVIEW=true test/preview_test.dart
// after cargo build --manifest-path native/Cargo.toml.
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saku/ledger.dart';
import 'package:saku/main.dart';
import 'package:saku/models.dart';

Future<void> _loadFonts() async {
  final fonts =
      jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
  final requiredFonts = {
    'PlusJakarta',
    'MaterialIcons',
    'packages/lucide_icons_flutter/Lucide',
  };
  for (final font in fonts) {
    final family = font['family'] as String;
    if (!requiredFonts.remove(family)) continue;
    final loader = FontLoader(family);
    for (final face in font['fonts']) {
      loader.addFont(rootBundle.load(face['asset']));
    }
    await loader.load();
  }
  expect(
    requiredFonts,
    isEmpty,
    reason: 'Ada font pratinjau yang belum dimuat.',
  );
}

void _sampleData(Book Function(Json) call) {
  void add(String day, String category, int amount, String note) {
    call({
      'month': '2026-12',
      'action': 'add',
      'entry': Entry(
        kind: category == 'salary' ? 'income' : 'expense',
        amount: amount,
        category: category,
        date: '2026-$day',
        note: note,
      ).toJson(),
    });
  }

  for (final (month, income, expense) in const [
    ('07', 6250000, 4150000),
    ('08', 5750000, 6625000),
    ('09', 7450000, 4750000),
    ('10', 6500000, 5125000),
    ('11', 5250000, 6165000),
  ]) {
    add('$month-12', 'salary', income, 'Gaji bulanan');
    add('$month-28', 'bills', expense, 'Biaya bulanan');
  }
  add('12-01', 'bills', 1325000, 'Sewa kos');
  add('12-04', 'transport', 382000, 'Tiket kereta');
  add('12-06', 'food', 503000, 'Belanja dapur');
  add('12-08', 'fun', 255000, 'Nonton konser');
  add('12-11', 'shopping', 720000, 'Sepatu olahraga');
  add('12-13', 'transport', 18000, 'Ojek online');
  add('12-14', 'salary', 7500000, 'Gaji bulanan');
  add('12-14', 'food', 32000, 'Makan siang');
}

void main() {
  testWidgets('Pratinjau Saku dengan data contoh terpisah', (tester) async {
    final oldShadows = debugDisableShadows;
    debugDisableShadows = false;
    try {
      const ratio = 3.0;
      tester.view.devicePixelRatio = ratio;
      tester.view.physicalSize = const Size(393 * ratio, 852 * ratio);
      addTearDown(tester.view.reset);
      await tester.runAsync(_loadFonts);

      final name = Platform.isWindows
          ? 'saku.dll'
          : Platform.isMacOS
          ? 'libsaku.dylib'
          : 'libsaku.so';
      final library = File('native/target/debug/$name').absolute;
      expect(
        library.existsSync(),
        isTrue,
        reason: 'Jalankan cargo build --manifest-path native/Cargo.toml.',
      );
      final tmp = Directory.systemTemp.createTempSync('saku-preview-');
      final ledger = File('${tmp.path}/preview.json');
      addTearDown(() {
        tmp.deleteSync(recursive: true);
      });
      Book call(Json request) => runLedger(library.path, ledger.path, request);

      final boundaryKey = GlobalKey();
      Future<void> launch() async {
        await tester.pumpWidget(
          RepaintBoundary(
            key: boundaryKey,
            child: ColoredBox(
              color: Colors.white,
              child: SakuApp(
                key: UniqueKey(),
                ledger: (request) async => call(request),
                today: DateTime(2026, 12, 14),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      Future<void> capture(String name) async {
        await tester.pumpAndSettle();
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byKey(boundaryKey),
        );
        await tester.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: ratio);
          try {
            final png = await image.toByteData(format: ui.ImageByteFormat.png);
            final output = File('dist/$name.png');
            await output.parent.create(recursive: true);
            await output.writeAsBytes(png!.buffer.asUint8List());
          } finally {
            image.dispose();
          }
        });
      }

      await launch();
      await capture('kosong');
      _sampleData(call);
      await launch();
      await capture('beranda');
      await tester.tap(find.text('6 bulan'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Kategori'));
      await capture('kategori');
      await tester.tap(find.text('Riwayat'));
      await capture('riwayat');
      await tester.tap(find.byTooltip('Tambah transaksi'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const ValueKey('amount')), '45000');
      await tester.enterText(find.byKey(const ValueKey('note')), 'Makan malam');
      FocusManager.instance.primaryFocus?.unfocus();
      await capture('tambah');
      await launch();
      await tester.tap(find.byKey(const ValueKey('pick-period')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Rentang tanggal'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('30 hari terakhir'));
      await capture('pilih-periode');
      await tester.tap(find.text('Terapkan'));
      await capture('periode');
      for (final (category, amount, note) in [
        ('salary', 282500, 'Monthly salary'),
        ('bills', 81200, 'Rent'),
        ('transport', 8990, 'Train pass'),
        ('food', 1245, 'Lunch'),
      ]) {
        call({
          'month': '2026-12',
          'currency': 'USD',
          'action': 'add',
          'entry': Entry(
            kind: category == 'salary' ? 'income' : 'expense',
            amount: amount,
            category: category,
            date: '2026-12-14',
            note: note,
          ).toJson(),
        });
      }
      await launch();
      await tester.tap(find.byKey(const ValueKey('pick-language')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('language-en')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('apply-settings')));
      await capture('english');
    } finally {
      debugDisableShadows = oldShadows;
    }
  }, skip: !const bool.fromEnvironment('SAKU_PREVIEW'));
}
