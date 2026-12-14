import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'balance.dart';
import 'chart.dart';
import 'design.dart';
import 'editor.dart';
import 'ledger.dart';
import 'models.dart';
import 'period.dart';
import 'transactions.dart';

void main() {
  LucideIcons.forceCompileTimeTreeShaking();
  LicenseRegistry.addLicense(() async* {
    final license = await rootBundle.loadString('assets/fonts/OFL.txt');
    yield LicenseEntryWithLineBreaks(['Plus Jakarta Sans'], license);
  });
  runApp(const SakuApp());
}

class SakuApp extends StatelessWidget {
  const SakuApp({super.key, this.ledger = androidLedger, this.today});

  final Ledger ledger;
  final DateTime? today;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Saku',
    debugShowCheckedModeBanner: false,
    locale: const Locale('id'),
    supportedLocales: const [Locale('id')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    theme: ThemeData(
      useMaterial3: true,
      fontFamily: 'PlusJakarta',
      scaffoldBackgroundColor: paper,
      colorScheme: ColorScheme.fromSeed(
        seedColor: primary,
        primary: primary,
        surface: Colors.white,
        onSurface: ink,
      ),
      visualDensity: VisualDensity.standard,
    ),
    home: _Home(ledger: ledger, today: today),
  );
}

class _Home extends StatefulWidget {
  const _Home({required this.ledger, this.today});
  final Ledger ledger;
  final DateTime? today;

  @override
  State<_Home> createState() => _HomeState();
}

class _HomeState extends State<_Home> {
  Book? _book;
  bool _masked = false;
  bool _history = false;
  bool _loading = false;
  String? _error;
  DateTime get today => widget.today ?? DateTime.now();

  @override
  void initState() {
    super.initState();
    _load(monthly(isoMonth(today)));
  }

  Future<void> _load(Period period) async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await widget.ledger({
        'action': 'view',
        ...period.toJson(),
      });
      if (mounted) setState(() => _book = result);
    } catch (e) {
      if (!mounted) return;
      final error = e is LedgerError
          ? e.message
          : 'Penyimpanan tidak dapat dibuka.';
      if (_book == null) {
        setState(() => _error = error);
      } else {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error)));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _pickPeriod() async {
    FocusScope.of(context).unfocus();
    final period = await showModalBottomSheet<Period>(
      context: context,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => PeriodPicker(selected: _book!.period, today: today),
    );
    if (mounted && period != null && period != _book!.period) {
      await _load(period);
    }
  }

  Future<void> _edit([Entry? entry]) async {
    if (_book == null || _loading) return;
    FocusScope.of(context).unfocus();
    final period = _book!.period;
    final initial = entry != null
        ? DateTime.parse(entry.date)
        : period.contains(isoDate(today))
        ? today
        : DateTime.parse(period.start ?? '${period.month}-01');
    final result = await Navigator.push<Book>(
      context,
      MaterialPageRoute(
        builder: (_) => Editor(
          ledger: widget.ledger,
          entry: entry,
          initialDate: initial,
          period: period,
        ),
        fullscreenDialog: true,
      ),
    );
    if (result != null && mounted) {
      setState(() {
        _book = result;
        if (entry == null) _history = false;
      });
    }
  }

  void _switchTab(bool history) {
    FocusScope.of(context).unfocus();
    setState(() => _history = history);
  }

  @override
  Widget build(BuildContext context) {
    final book = _book;
    if (book == null) {
      return Scaffold(
        body: Center(
          child: _error == null
              ? const CircularProgressIndicator()
              : Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        LucideIcons.circleAlert,
                        color: redText,
                        size: 36,
                      ),
                      const SizedBox(height: 14),
                      Text(_error!, textAlign: TextAlign.center),
                      TextButton(
                        onPressed: () => _load(monthly(isoMonth(today))),
                        child: const Text('Coba lagi'),
                      ),
                    ],
                  ),
                ),
        ),
      );
    }
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(
        statusBarColor: Colors.transparent,
        systemNavigationBarColor: Colors.white,
      ),
      child: PopScope(
        canPop: !_history,
        onPopInvokedWithResult: (popped, _) {
          if (!popped && _history) _switchTab(false);
        },
        child: Scaffold(
          body: SafeArea(
            bottom: false,
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 600),
                child: Padding(
                  padding: EdgeInsets.symmetric(
                    horizontal: MediaQuery.sizeOf(context).width < 360
                        ? 14
                        : 20,
                  ),
                  child: Column(
                    children: [
                      _header(book),
                      Expanded(
                        child: _history
                            ? HistoryView(
                                key: ValueKey(book.period),
                                book: book,
                                masked: _masked,
                                onEdit: _edit,
                              )
                            : _dashboard(book),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          bottomNavigationBar: _navigation(),
        ),
      ),
    );
  }

  Widget _header(Book book) {
    final period = book.period;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: _history
                    ? const Text(
                        'Riwayat',
                        style: TextStyle(
                          fontSize: 25,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -1,
                          color: ink,
                        ),
                      )
                    : const Brand(),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Flexible(
            flex: 2,
            child: Material(
              color: Colors.white,
              shape: const StadiumBorder(side: BorderSide(color: line)),
              child: InkWell(
                key: const ValueKey('pick-period'),
                onTap: _loading ? null : _pickPeriod,
                customBorder: const StadiumBorder(),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    vertical: 12,
                    horizontal: 14,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        LucideIcons.calendarDays,
                        size: 16,
                        color: primary,
                      ),
                      const SizedBox(width: 8),
                      Flexible(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            period.isRange
                                ? rangeLabel(period.start!, period.end!)
                                : monthLabel(period.month),
                            style: label.copyWith(fontSize: 13),
                          ),
                        ),
                      ),
                      const SizedBox(width: 7),
                      const Icon(LucideIcons.chevronDown, size: 15, color: ink),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _dashboard(Book book) {
    return SingleChildScrollView(
      clipBehavior: Clip.hardEdge,
      padding: const EdgeInsets.only(bottom: 25),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BalanceCard(
            book: book,
            masked: _masked,
            onToggle: () => setState(() => _masked = !_masked),
          ),
          const SizedBox(height: 19),
          CashChart(
            months: book.months,
            categories: book.categories,
            expense: book.expense,
            masked: _masked,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              const Expanded(child: Text('Transaksi terbaru', style: heading)),
              if (book.entries.isNotEmpty)
                TextButton(
                  onPressed: () => _switchTab(true),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.only(left: 8),
                  ),
                  child: const Text(
                    'Lihat semua',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
                  ),
                ),
            ],
          ),
          if (book.entries.isEmpty) ...[
            const SizedBox(height: 12),
            Material(
              borderRadius: BorderRadius.circular(20),
              color: Colors.white,
              child: InkWell(
                onTap: _edit,
                borderRadius: BorderRadius.circular(20),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Row(
                    children: [
                      const CircleAvatar(
                        backgroundColor: lilac,
                        radius: 22,
                        child: Icon(
                          LucideIcons.notebookPen,
                          size: 20,
                          color: primary,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          book.count == 0
                              ? 'Catat transaksi pertama'
                              : book.period.isRange
                              ? 'Catat transaksi pada periode ini'
                              : 'Catat transaksi bulan ini',
                          style: label.copyWith(color: primary),
                        ),
                      ),
                      const Icon(
                        LucideIcons.chevronRight,
                        color: primary,
                        size: 18,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ] else
            for (final entry in book.entries.take(5))
              TransactionTile(
                entry: entry,
                masked: _masked,
                includeDate: true,
                onTap: () => _edit(entry),
              ),
        ],
      ),
    );
  }

  Widget _navigation() {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: line)),
        boxShadow: [
          BoxShadow(
            color: Color(0x090D0D35),
            blurRadius: 18,
            offset: Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Center(
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Row(
              children: [
                _tab(false, LucideIcons.house, 'Beranda'),
                Transform.translate(
                  offset: const Offset(0, -7),
                  child: FloatingActionButton(
                    tooltip: 'Tambah transaksi',
                    onPressed: _loading ? null : _edit,
                    elevation: 4,
                    highlightElevation: 6,
                    foregroundColor: Colors.white,
                    backgroundColor: primary,
                    shape: const CircleBorder(),
                    child: const Icon(LucideIcons.plus, size: 28),
                  ),
                ),
                _tab(true, LucideIcons.history, 'Riwayat'),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _tab(bool history, IconData icon, String title) {
    final active = _history == history;
    final color = active ? primary : muted;
    return Expanded(
      child: Semantics(
        selected: active,
        button: true,
        child: InkWell(
          onTap: () => _switchTab(history),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 13),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 22, color: color),
                const SizedBox(height: 5),
                Text(
                  title,
                  style: detail.copyWith(
                    fontSize: 11.5,
                    color: color,
                    fontWeight: active ? FontWeight.w800 : FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
