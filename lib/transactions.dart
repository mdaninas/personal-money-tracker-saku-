import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'design.dart';
import 'models.dart';

class TransactionTile extends StatelessWidget {
  const TransactionTile({
    super.key,
    required this.entry,
    required this.masked,
    required this.onTap,
    this.includeDate = false,
  });
  final Entry entry;
  final bool masked;
  final VoidCallback onTap;
  final bool includeDate;

  @override
  Widget build(BuildContext context) {
    final category = categoryFor(entry.kind, entry.category);
    final title = entry.note.isEmpty ? category.label : entry.note;
    final type = entry.isIncome ? 'Pemasukan' : 'Pengeluaran';
    final subtitle = entry.note.isEmpty ? type : category.label;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 11),
          child: Row(
            children: [
              CategoryIcon(category),
              const SizedBox(width: 12),
              Expanded(
                flex: 11,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      includeDate
                          ? '$subtitle  ·  ${dateLabel(entry.date, short: true)}'
                          : subtitle,
                      style: detail,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                flex: 10,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      masked
                          ? hiddenAmount
                          : '${entry.isIncome ? '+' : '−'}${rupiah(entry.amount)}',
                      style: label.copyWith(
                        fontWeight: FontWeight.w800,
                        color: entry.isIncome ? greenText : redText,
                      ),
                    ),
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

class HistoryView extends StatefulWidget {
  const HistoryView({
    super.key,
    required this.book,
    required this.masked,
    required this.onEdit,
  });
  final Book book;
  final bool masked;
  final ValueChanged<Entry> onEdit;

  @override
  State<HistoryView> createState() => _HistoryViewState();
}

class _HistoryViewState extends State<HistoryView> {
  final _search = TextEditingController();
  String? _kind;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _search.text.trim().toLowerCase();
    final entries = widget.book.entries.where((entry) {
      if (_kind != null && entry.kind != _kind) return false;
      return query.isEmpty ||
          entry.note.toLowerCase().contains(query) ||
          categoryFor(
            entry.kind,
            entry.category,
          ).label.toLowerCase().contains(query);
    }).toList();
    final searching = query.isNotEmpty || _kind != null;
    final border = OutlineInputBorder(
      borderRadius: BorderRadius.circular(17),
      borderSide: const BorderSide(color: line),
    );
    return CustomScrollView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      slivers: [
        SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextField(
                controller: _search,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(
                  hintText: 'Cari catatan atau kategori',
                  hintStyle: detail.copyWith(fontSize: 14),
                  fillColor: Colors.white,
                  filled: true,
                  prefixIcon: const Icon(
                    LucideIcons.search,
                    size: 19,
                    color: muted,
                  ),
                  suffixIcon: _search.text.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Hapus pencarian',
                          icon: const Icon(LucideIcons.x, size: 18),
                          onPressed: () => setState(_search.clear),
                        ),
                  border: border,
                  enabledBorder: border,
                ),
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: [
                  for (final (id, name) in const [
                    (null, 'Semua'),
                    ('income', 'Pemasukan'),
                    ('expense', 'Pengeluaran'),
                  ])
                    ChoiceChip(
                      label: Text(name),
                      showCheckmark: false,
                      selected: _kind == id,
                      onSelected: (selected) =>
                          setState(() => _kind = selected ? id : null),
                      selectedColor: primary,
                      backgroundColor: Colors.white,
                      side: BorderSide(color: _kind == id ? primary : line),
                      shape: const StadiumBorder(),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 7,
                      ),
                      labelStyle: detail.copyWith(
                        fontWeight: FontWeight.w700,
                        color: _kind == id ? Colors.white : muted,
                      ),
                    ),
                ],
              ),
              if (entries.isEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 60),
                  child: Center(
                    child: Column(
                      children: [
                        Icon(
                          searching
                              ? LucideIcons.search
                              : LucideIcons.receiptText,
                          size: 34,
                          color: muted,
                        ),
                        const SizedBox(height: 14),
                        Text(
                          searching
                              ? 'Transaksi tidak ditemukan'
                              : widget.book.period.isRange
                              ? 'Belum ada transaksi pada periode ini'
                              : 'Belum ada transaksi bulan ini',
                          textAlign: TextAlign.center,
                          style: label,
                        ),
                        if (searching)
                          TextButton(
                            onPressed: () => setState(() {
                              _search.clear();
                              _kind = null;
                            }),
                            child: const Text('Atur ulang filter'),
                          ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
        SliverList.builder(
          itemCount: entries.length,
          itemBuilder: (context, index) {
            final entry = entries[index];
            final first = index == 0 || entries[index - 1].date != entry.date;
            final last =
                index + 1 == entries.length ||
                entries[index + 1].date != entry.date;
            const radius = Radius.circular(20);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (first)
                  Padding(
                    padding: const EdgeInsets.only(top: 21, bottom: 10),
                    child: Text(dateLabel(entry.date), style: label),
                  ),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.vertical(
                      top: first ? radius : Radius.zero,
                      bottom: last ? radius : Radius.zero,
                    ),
                  ),
                  child: Column(
                    children: [
                      if (!first) const Divider(height: 1, color: line),
                      TransactionTile(
                        entry: entry,
                        masked: widget.masked,
                        onTap: () => widget.onEdit(entry),
                      ),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 30)),
      ],
    );
  }
}
