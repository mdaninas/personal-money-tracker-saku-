import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'balance.dart';
import 'chart.dart';
import 'currency.dart';
import 'design.dart';
import 'device.dart';
import 'editor.dart';
import 'language.dart';
import 'ledger.dart';
import 'models.dart';
import 'period.dart';
import 'strings.dart';
import 'transactions.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LucideIcons.forceCompileTimeTreeShaking();
  LicenseRegistry.addLicense(() async* {
    final license = await rootBundle.loadString('assets/fonts/OFL.txt');
    yield LicenseEntryWithLineBreaks(['Plus Jakarta Sans'], license);
  });
  runApp(
    SakuApp(
      initialSettings: await readPreferences(),
      onSettingsChanged: savePreferences,
    ),
  );
}

class SakuApp extends StatefulWidget {
  const SakuApp({
    super.key,
    this.ledger = androidLedger,
    this.today,
    this.initialSettings = const (language: 'id', currency: Currency.idr),
    this.onSettingsChanged,
  });

  final Ledger ledger;
  final DateTime? today;
  final Preferences initialSettings;
  final Future<void> Function(Preferences)? onSettingsChanged;

  @override
  State<SakuApp> createState() => _SakuAppState();
}

class _SakuAppState extends State<SakuApp> {
  late Preferences _settings = widget.initialSettings;

  Future<void> _changeSettings(Preferences settings) async {
    await widget.onSettingsChanged?.call(settings);
    if (mounted) setState(() => _settings = settings);
  }

  @override
  Widget build(BuildContext context) {
    final currency = _settings.currency;
    return CurrencyScope(
      currency: currency,
      child: MaterialApp(
        title: 'Saku',
        debugShowCheckedModeBanner: false,
        locale: Locale(_settings.language),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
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
        home: _Home(
          currency: currency,
          ledger: (request) =>
              widget.ledger({...request, 'currency': currency.code}),
          today: widget.today,
          setPreferences: _changeSettings,
        ),
      ),
    );
  }
}

class _Home extends StatefulWidget {
  const _Home({
    required this.ledger,
    this.today,
    required this.setPreferences,
    required this.currency,
  });
  final Future<void> Function(Preferences) setPreferences;
  final Currency currency;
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

  @override
  void didUpdateWidget(_Home oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.currency == oldWidget.currency) return;
    // Never render a previous ledger under the new currency symbol.
    final period = _book?.period ?? monthly(isoMonth(today));
    _book = null;
    _load(period);
  }

  Future<void> _applySettings(Preferences settings) async {
    if (_loading) return;
    setState(() => _loading = true);
    try {
      await widget.setPreferences(settings);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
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
      final error = e is LedgerError ? e.message : 'storageFailed';
      if (_book == null) {
        setState(() => _error = error);
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.l10n.errorText(error, widget.currency)),
          ),
        );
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
                      Text(
                        context.l10n.errorText(_error!, widget.currency),
                        textAlign: TextAlign.center,
                      ),
                      TextButton(
                        onPressed: _loading
                            ? null
                            : () => _load(monthly(isoMonth(today))),
                        child: Text(context.l10n.retry),
                      ),
                      LanguageButton(
                        onChanged: _loading ? null : _applySettings,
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
            flex: 2,
            child: Align(
              alignment: Alignment.centerLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: _history
                    ? Text(
                        context.l10n.history,
                        style: const TextStyle(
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
          const SizedBox(width: 8),
          Expanded(
            flex: 3,
            child: Align(
              alignment: Alignment.centerRight,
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
                      horizontal: 10,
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
                                  ? context.l10n.rangeLabel(
                                      period.start!,
                                      period.end!,
                                    )
                                  : context.l10n.monthLabel(period.month),
                              style: label.copyWith(fontSize: 13),
                            ),
                          ),
                        ),
                        const SizedBox(width: 7),
                        const Icon(
                          LucideIcons.chevronDown,
                          size: 15,
                          color: ink,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(width: 6),
          LanguageButton(onChanged: _loading ? null : _applySettings),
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
              Expanded(child: Text(context.l10n.recent, style: heading)),
              if (book.entries.isNotEmpty)
                TextButton(
                  onPressed: () => _switchTab(true),
                  style: TextButton.styleFrom(
                    padding: const EdgeInsets.only(left: 8),
                  ),
                  child: Text(
                    context.l10n.viewAll,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
                    ),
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
                              ? context.l10n.firstEntry
                              : book.period.isRange
                              ? context.l10n.addInPeriod
                              : context.l10n.addInMonth,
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
                _tab(false, LucideIcons.house, context.l10n.home),
                Transform.translate(
                  offset: const Offset(0, -7),
                  child: FloatingActionButton(
                    tooltip: context.l10n.addEntry,
                    onPressed: _loading ? null : _edit,
                    elevation: 4,
                    highlightElevation: 6,
                    foregroundColor: Colors.white,
                    backgroundColor: primary,
                    shape: const CircleBorder(),
                    child: const Icon(LucideIcons.plus, size: 28),
                  ),
                ),
                _tab(true, LucideIcons.history, context.l10n.history),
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
