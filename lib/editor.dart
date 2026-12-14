import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'design.dart';
import 'models.dart';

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
  late final _amount = TextEditingController(
    text: widget.entry == null ? '' : thousands(widget.entry!.amount),
  );
  late final _note = TextEditingController(text: widget.entry?.note);
  late DateTime _date = widget.initialDate;
  late String _kind = widget.entry?.kind ?? 'expense';
  late String _category = widget.entry?.category ?? 'food';
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _submit({bool delete = false}) async {
    if (_saving) return;
    FocusScope.of(context).unfocus();
    final raw = _amount.text.replaceAll('.', '');
    if (!delete && raw.length > 12) {
      setState(() => _error = 'Nominal maksimal Rp999.999.999.999.');
      return;
    }
    final amount = int.tryParse(raw) ?? 0;
    if (!delete && amount <= 0) {
      setState(() => _error = 'Masukkan nominal lebih dari Rp0.');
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
            amount: amount,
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
            ? e.message
            : 'Transaksi gagal disimpan. Coba lagi.';
      });
    }
  }

  Future<void> _confirmDelete() async {
    FocusScope.of(context).unfocus();
    final approved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Colors.white,
        title: const Text('Hapus transaksi?', style: heading),
        content: const Text(
          'Transaksi akan dihapus dari riwayat dan saldo akan dihitung ulang.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: redText),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Hapus'),
          ),
        ],
      ),
    );
    if (approved == true && mounted) await _submit(delete: true);
  }

  Future<void> _pickDate() async {
    FocusScope.of(context).unfocus();
    final result = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(1900),
      lastDate: DateTime(2100, 12, 31),
      helpText: 'Pilih tanggal transaksi',
      confirmText: 'Pilih',
    );
    if (result != null && mounted) setState(() => _date = result);
  }

  @override
  Widget build(BuildContext context) {
    final editing = widget.entry != null;
    return PopScope(
      canPop: !_saving,
      child: Scaffold(
        backgroundColor: Colors.white,
        appBar: AppBar(
          title: Text(
            editing ? 'Ubah transaksi' : 'Tambah transaksi',
            style: heading,
          ),
          centerTitle: true,
          backgroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          leading: IconButton(
            tooltip: 'Kembali',
            onPressed: () => Navigator.maybePop(context),
            icon: const Icon(LucideIcons.arrowLeft, size: 22),
          ),
          actions: [
            if (editing)
              IconButton(
                tooltip: 'Hapus transaksi',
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
                          const Text('Nominal', style: label),
                          const SizedBox(height: 4),
                          TextField(
                            key: const ValueKey('amount'),
                            controller: _amount,
                            inputFormatters: [MoneyFormatter()],
                            keyboardType: TextInputType.number,
                            textInputAction: TextInputAction.done,
                            style: const TextStyle(
                              fontSize: 30,
                              color: ink,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -1,
                            ),
                            decoration: const InputDecoration(
                              isDense: true,
                              hintText: '0',
                              prefixIcon: Text(
                                'Rp ',
                                style: TextStyle(
                                  color: primary,
                                  fontSize: 24,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              prefixIconConstraints: BoxConstraints(),
                              hintStyle: TextStyle(color: Color(0xffC6C7D6)),
                              enabledBorder: UnderlineInputBorder(
                                borderSide: BorderSide(color: line),
                              ),
                            ),
                            onChanged: (_) {
                              if (_error != null) setState(() => _error = null);
                            },
                          ),
                          const SizedBox(height: 24),
                          const Text('Kategori', style: label),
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
                          const Text('Tanggal', style: label),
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
                                        dateLabel(isoDate(_date)),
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
                            const Padding(
                              padding: EdgeInsets.only(top: 8),
                              child: Text(
                                'Tanggal ini di luar periode pilihan. Transaksi akan tersimpan, tetapi tidak terlihat dengan filter ini.',
                                style: detail,
                              ),
                            ),
                          const SizedBox(height: 22),
                          const Row(
                            children: [
                              Flexible(child: Text('Catatan', style: label)),
                              SizedBox(width: 6),
                              Flexible(
                                child: Text('(opsional)', style: detail),
                              ),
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
                                  ? 'Misalnya, gaji bulanan'
                                  : 'Misalnya, makan siang',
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
                                  editing
                                      ? 'Simpan perubahan'
                                      : 'Simpan transaksi',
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
                  category.label,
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
    return Container(
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: paper,
        borderRadius: BorderRadius.circular(17),
      ),
      child: Row(
        children: [
          for (final (id, name, icon, color) in [
            ('expense', 'Pengeluaran', LucideIcons.arrowUpRight, redText),
            ('income', 'Pemasukan', LucideIcons.arrowDownLeft, greenText),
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
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    // Validate pasted text separately from the grouping dots we inserted.
    final old = oldValue.text;
    final next = newValue.text;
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
    if (!deleting &&
        added.isNotEmpty &&
        !RegExp(r'^\d+$').hasMatch(added) &&
        !RegExp(
          r'^(?:Rp\s*)?(?:\d+|\d{1,3}(?:\.\d{3})+)$',
          caseSensitive: false,
        ).hasMatch(next)) {
      return oldValue;
    }
    final digits = next.replaceAll(RegExp(r'\D'), '');
    if (digits.isEmpty) return TextEditingValue.empty;
    // Keep an oversized value visible. Never silently save a truncated amount.
    if (digits.length > 12) {
      return TextEditingValue(
        text: digits,
        selection: TextSelection.collapsed(offset: digits.length),
      );
    }
    final formatted = thousands(int.parse(digits));
    final cursor = newValue.selection.extentOffset.clamp(
      0,
      newValue.text.length,
    );
    final rightDigits = newValue.text
        .substring(cursor)
        .replaceAll(RegExp(r'\D'), '')
        .length;
    var offset = formatted.length;
    for (int remaining = rightDigits; remaining > 0 && offset > 0;) {
      if (formatted[--offset] != '.') remaining--;
    }
    if (offset > 0 &&
        formatted[offset - 1] == '.' &&
        next.length < old.length) {
      offset--;
    }
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: offset),
    );
  }
}
