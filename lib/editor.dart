import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'currency.dart';
import 'design.dart';
import 'models.dart';
import 'strings.dart';

class Editor extends StatefulWidget {
  const Editor({
    super.key,
    required this.ledger,
    required this.initialDate,
    required this.period,
    this.entry,
  });

  final Ledger ledger;
  final Entry? entry;
  final DateTime initialDate;
  final Period period;

  @override
  State<Editor> createState() => _EditorState();
}

class _EditorState extends State<Editor> {
  final _amount = TextEditingController();
  MoneyFormatter? _money;
  late final _note = TextEditingController(text: widget.entry?.note);
  late DateTime _date = widget.initialDate;
  late String _kind = widget.entry?.kind ?? 'expense';
  late String _category = widget.entry?.category ?? 'food';
  bool _saving = false;
  String? _error;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final d = context.l10n;
    final currency = Currency.of(context);
    final previous = _money?.separator;
    if (previous == null) {
      final entry = widget.entry;
      if (entry != null) {
        _amount.text = currency.amount(entry.amount, d.groupSeparator);
      }
    } else if (previous != d.groupSeparator) {
      // Swap the decimal and grouping marks together, preserving the cursor.
      _amount.value = _amount.value.copyWith(
        text: _amount.text.replaceAllMapped(
          RegExp(r'[.,]'),
          (match) => match[0] == previous ? d.groupSeparator : previous,
        ),
      );
    }
    _money = MoneyFormatter(currency: currency, separator: d.groupSeparator);
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _submit({bool delete = false}) async {
    if (_saving) return;
    FocusScope.of(context).unfocus();
    final d = context.l10n;
    final money = _money!;
    final currency = money.currency;
    final amount = money.minorUnits(_amount.text);
    if (!delete && (amount == null || amount > maxMinorUnits)) {
      final maximum = currency.format(maxMinorUnits, d.groupSeparator);
      setState(() => _error = d.amountMax(maximum));
      return;
    }
    if (!delete && amount == 0) {
      final zero = currency.format(0, d.groupSeparator);
      setState(() => _error = d.amountPositive(zero));
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final original = widget.entry;
    try {
      final result = await widget.ledger({
        'action': delete
            ? 'delete'
            : original == null
            ? 'add'
            : 'edit',
        if (widget.period.isRange || delete)
          ...widget.period.toJson()
        else
          'month': isoMonth(_date),
        if (original != null) 'id': original.id,
        if (!delete)
          'entry': Entry(
            kind: _kind,
            amount: amount!,
            date: isoDate(_date),
            category: _category,
            note: _note.text.trim(),
          ).toJson(),
      });
      if (mounted) Navigator.of(context).pop(result);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = e is LedgerError
            ? d.errorText(e.message, currency)
            : d.saveFailed;
      });
    }
  }

  Future<void> _confirmDelete() async {
    FocusScope.of(context).unfocus();
    final d = context.l10n;
    final approved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        title: Text(d.deleteQuestion, style: heading),
        content: Text(d.deleteHint),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(d.cancel),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: redText),
            onPressed: () => Navigator.pop(context, true),
            child: Text(d.delete),
          ),
        ],
      ),
    );
    if (approved == true && mounted) await _submit(delete: true);
  }

  Future<void> _pickDate() async {
    FocusScope.of(context).unfocus();
    final d = context.l10n;
    final result = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(1900),
      lastDate: DateTime(2100, 12, 31),
      helpText: d.pickEntryDate,
      confirmText: d.choose,
    );
    if (result != null && mounted) setState(() => _date = result);
  }

  @override
  Widget build(BuildContext context) {
    final d = context.l10n;
    final editing = widget.entry != null;
    final currency = _money!.currency;
    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          title: Text(editing ? d.editEntry : d.addEntry, style: heading),
          centerTitle: true,
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          leading: IconButton(
            tooltip: d.back,
            onPressed: () => Navigator.maybePop(context),
            icon: const Icon(LucideIcons.arrowLeft, size: 22),
          ),
          actions: [
            if (editing)
              IconButton(
                tooltip: d.deleteEntry,
                onPressed: _saving ? null : _confirmDelete,
                icon: const Icon(LucideIcons.trash2, color: redText, size: 21),
              ),
            const SizedBox(width: 8),
          ],
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 550),
              child: Column(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ColoredSegments(
                            value: _kind,
                            onChanged: (kind) {
                              if (kind == _kind) return;
                              setState(() {
                                _kind = kind;
                                _category = categoriesByKind[kind]!.keys.first;
                              });
                            },
                          ),
                          const SizedBox(height: 28),
                          Text(d.amount, style: label),
                          const SizedBox(height: 4),
                          TextField(
                            key: const ValueKey('amount'),
                            controller: _amount,
                            inputFormatters: [_money!],
                            keyboardType: TextInputType.numberWithOptions(
                              decimal: currency.digits > 0,
                            ),
                            textInputAction: TextInputAction.done,
                            style: const TextStyle(
                              fontSize: 30,
                              color: ink,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -1,
                            ),
                            decoration: InputDecoration(
                              isDense: true,
                              hintText: currency.amount(0, d.groupSeparator),
                              prefixIcon: Text(
                                '${currency.symbol} ',
                                style: const TextStyle(
                                  color: primary,
                                  fontSize: 24,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              prefixIconConstraints: const BoxConstraints(),
                              hintStyle: const TextStyle(
                                color: Color(0xffC6C7D6),
                              ),
                              enabledBorder: const UnderlineInputBorder(
                                borderSide: BorderSide(color: line),
                              ),
                            ),
                            onChanged: (_) {
                              if (_error != null) setState(() => _error = null);
                            },
                          ),
                          const SizedBox(height: 24),
                          Text(d.categoryView, style: label),
                          const SizedBox(height: 12),
                          LayoutBuilder(
                            builder: (context, box) {
                              final width =
                                  box.maxWidth / (box.maxWidth < 320 ? 3 : 4);
                              return Wrap(
                                runSpacing: 8,
                                children: [
                                  for (final item
                                      in categoriesByKind[_kind]!.entries)
                                    SizedBox(
                                      width: width,
                                      child: _choice(item.key, item.value),
                                    ),
                                ],
                              );
                            },
                          ),
                          const SizedBox(height: 22),
                          Text(d.date, style: label),
                          const SizedBox(height: 9),
                          Material(
                            shape: RoundedRectangleBorder(
                              side: const BorderSide(color: line),
                              borderRadius: BorderRadius.circular(15),
                            ),
                            color: Colors.white,
                            child: InkWell(
                              onTap: _pickDate,
                              borderRadius: BorderRadius.circular(15),
                              child: Padding(
                                padding: const EdgeInsets.all(15),
                                child: Row(
                                  children: [
                                    const Icon(
                                      LucideIcons.calendarDays,
                                      color: primary,
                                      size: 19,
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Text(
                                        d.dateLabel(isoDate(_date)),
                                        style: label.copyWith(
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                    const Icon(
                                      LucideIcons.chevronRight,
                                      color: muted,
                                      size: 17,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          if (widget.period.isRange &&
                              !widget.period.contains(isoDate(_date)))
                            Padding(
                              padding: const EdgeInsets.only(top: 8),
                              child: Text(d.outsidePeriod, style: detail),
                            ),
                          const SizedBox(height: 22),
                          Row(
                            children: [
                              Flexible(child: Text(d.note, style: label)),
                              const SizedBox(width: 6),
                              Flexible(child: Text(d.optional, style: detail)),
                            ],
                          ),
                          const SizedBox(height: 9),
                          TextField(
                            key: const ValueKey('note'),
                            controller: _note,
                            maxLength: 100,
                            textCapitalization: TextCapitalization.sentences,
                            decoration: InputDecoration(
                              hintText: _kind == 'income'
                                  ? d.incomeExample
                                  : d.expenseExample,
                              counterText: '',
                              hintStyle: detail.copyWith(fontSize: 14),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(15),
                              ),
                              enabledBorder: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(15),
                                borderSide: const BorderSide(color: line),
                              ),
                              contentPadding: const EdgeInsets.symmetric(
                                vertical: 15,
                                horizontal: 16,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                    child: Column(
                      children: [
                        if (_error != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Text(
                              _error!,
                              style: const TextStyle(color: redText),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size.fromHeight(55),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(17),
                            ),
                          ),
                          onPressed: _saving ? null : _submit,
                          child: _saving
                              ? const SizedBox.square(
                                  dimension: 20,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : Text(
                                  editing ? d.saveChanges : d.saveEntry,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 16,
                                  ),
                                ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _choice(String id, Category category) {
    final selected = id == _category;
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        onTap: () => setState(() => _category = id),
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
          child: Column(
            children: [
              Stack(
                clipBehavior: Clip.none,
                children: [
                  CategoryIcon(category, selected: selected),
                  if (selected)
                    const Positioned(
                      right: -5,
                      top: -4,
                      child: CircleAvatar(
                        radius: 10,
                        backgroundColor: Colors.white,
                        child: CircleAvatar(
                          radius: 8,
                          backgroundColor: primary,
                          child: Icon(
                            LucideIcons.check,
                            size: 12,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 6),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  context.l10n.category(category.id),
                  style: detail.copyWith(
                    color: selected ? primary : ink,
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class ColoredSegments extends StatelessWidget {
  const ColoredSegments({
    super.key,
    required this.value,
    required this.onChanged,
  });
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final d = context.l10n;
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: paper,
        borderRadius: BorderRadius.circular(17),
      ),
      child: Row(
        children: [
          for (final (id, name, icon, color) in [
            ('expense', d.expense, LucideIcons.arrowUpRight, redText),
            ('income', d.income, LucideIcons.arrowDownLeft, greenText),
          ])
            Expanded(
              child: Semantics(
                selected: value == id,
                child: TextButton.icon(
                  onPressed: () => onChanged(id),
                  style: TextButton.styleFrom(
                    backgroundColor: value == id
                        ? Colors.white
                        : Colors.transparent,
                    foregroundColor: value == id ? color : muted,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 4,
                      vertical: 13,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(13),
                    ),
                  ),
                  icon: Icon(icon, size: 17),
                  label: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      name,
                      style: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class MoneyFormatter extends TextInputFormatter {
  MoneyFormatter({this.separator = '.', this.currency = Currency.idr})
    : assert(separator == '.' || separator == ',');

  final String separator;
  final Currency currency;
  String get _decimal => separator == ',' ? '.' : ',';

  late final _prefix = RegExp(
    '^(?:${RegExp.escape(currency.symbol)}|${currency.code}'
    '${currency == Currency.cny ? '|¥' : ''})'
    r'\s*',
    caseSensitive: false,
  );
  late final _grouped = RegExp(
    r'^\d{1,3}(?:'
    '${RegExp.escape(separator)}'
    r'\d{3})+$',
  );
  static final _notDigit = RegExp(r'\D');

  // A pasted value must be well grouped. Existing groups can be temporarily
  // misaligned when the user edits one digit in a formatted amount.
  ({String whole, String? fraction})? _parts(
    String text, {
    bool strict = true,
  }) {
    final split = text.indexOf(_decimal);
    final whole = split < 0 ? text : text.substring(0, split);
    final fraction = split < 0 ? null : text.substring(split + 1);
    if (fraction != null &&
        (currency.digits == 0 ||
            fraction.length > currency.digits ||
            _notDigit.hasMatch(fraction))) {
      return null;
    }
    if (strict && whole.contains(separator) && !_grouped.hasMatch(whole)) {
      return null;
    }
    final digits = whole.replaceAll(separator, '');
    if (_notDigit.hasMatch(digits)) return null;
    return (whole: digits, fraction: fraction);
  }

  // The editor and the Rust ledger use integer minor units end to end.
  int? minorUnits(String text) {
    final parts = _parts(text);
    if (parts == null) return null;
    final whole = parts.whole.isEmpty ? '0' : parts.whole;
    final fraction = (parts.fraction ?? '').padRight(currency.digits, '0');
    return int.tryParse('$whole$fraction');
  }

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final old = oldValue.text;
    // Japanese and Chinese keyboards can send full-width digits and symbols.
    final next = newValue.text.replaceAllMapped(
      RegExp('[０-９，．＄￥]'),
      (match) => match[0] == '￥'
          ? '¥'
          : String.fromCharCode(match[0]!.codeUnitAt(0) - 0xFEE0),
    );
    final start = oldValue.selection.isValid ? oldValue.selection.start : 0;
    final end = oldValue.selection.isValid
        ? oldValue.selection.end
        : old.length;
    final after = next.length - (old.length - end);
    final insertion =
        after >= start &&
        next.startsWith(old.substring(0, start)) &&
        next.endsWith(old.substring(end));
    final deleting =
        start == end &&
        next.length == old.length - 1 &&
        ((start > 0 && old.replaceRange(start - 1, start, '') == next) ||
            (start < old.length &&
                old.replaceRange(start, start + 1, '') == next));
    final added = insertion ? next.substring(start, after) : next;
    final parts = _parts(
      next.trim().replaceFirst(_prefix, ''),
      strict: !deleting && _notDigit.hasMatch(added),
    );
    if (parts == null) return oldValue;
    final digits = parts.whole;
    final fraction = parts.fraction;
    if (digits.isEmpty && fraction == null) return TextEditingValue.empty;
    // Keep oversized input visible so submission reports the real limit.
    final whole = digits.length > 12
        ? digits
        : thousands(
            int.parse(digits.isEmpty ? '0' : digits),
            separator: separator,
          );
    final formatted = fraction == null ? whole : '$whole$_decimal$fraction';
    final cursor = newValue.selection.isValid
        ? newValue.selection.extentOffset.clamp(0, next.length)
        : next.length;
    // Count the decimal point as editable, skipping only inserted grouping.
    final right = next.substring(cursor).replaceAll(separator, '').length;
    var offset = formatted.length;
    for (int remaining = right; remaining > 0 && offset > 0;) {
      if (formatted[--offset] != separator) remaining--;
    }
    if (offset > 0 &&
        formatted[offset - 1] == separator &&
        next.length < old.length) {
      offset--;
    }
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: offset),
    );
  }
}
