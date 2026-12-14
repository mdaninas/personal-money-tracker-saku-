import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'design.dart';
import 'models.dart';

enum _Scale {
  sixMonths('6 bulan'),
  daily('Harian'),
  weekly('Mingguan'),
  monthly('Bulanan'),
  grouped('Periode');

  const _Scale(this.label);
  final String label;

  static _Scale forBuckets(List<MonthTotal> buckets) {
    final start = buckets.firstOrNull?.start;
    if (start == null) return sixMonths;
    // Compare calendar days, independent of local daylight saving changes.
    final from = DateTime.parse('${start}T00:00:00Z');
    final to = DateTime.parse('${buckets.last.end}T00:00:00Z');
    final days = to.difference(from).inDays + 1;
    if (days <= 7) return daily;
    if (days <= 42) return weekly;
    return buckets.any((b) => b.start!.substring(0, 7) != b.month)
        ? grouped
        : monthly;
  }

  String tick(MonthTotal bucket, {required bool showYears}) {
    final lastMonth = monthLabel(bucket.month, short: true);
    if (this == sixMonths) return lastMonth;
    final start = bucket.start!;
    final end = bucket.end!;
    final sameMonth = start.substring(0, 7) == bucket.month;
    final firstYear = start.substring(0, 4);
    final lastYear = end.substring(0, 4);
    var year = showYears ? '\n$lastYear' : '';
    if (firstYear != lastYear) {
      year = firstYear.substring(0, 2) == lastYear.substring(0, 2)
          ? '\n’${firstYear.substring(2)}–’${lastYear.substring(2)}'
          : '\n$firstYear–\n$lastYear';
    }
    if (this == daily || this == weekly) {
      if (!sameMonth) {
        return '${dateLabel(start, short: true)}–\n${dateLabel(end, short: true)}$year';
      }
      final firstDay = int.parse(start.substring(8));
      final lastDay = int.parse(end.substring(8));
      final days = firstDay == lastDay ? '$firstDay' : '$firstDay–$lastDay';
      return '$days\n$lastMonth$year';
    }
    if (sameMonth) return '$lastMonth$year';
    return '${monthLabel(start, short: true)}–$lastMonth$year';
  }
}

String _bucketLabel(MonthTotal bucket) => bucket.start == null
    ? monthLabel(bucket.month)
    : rangeLabel(bucket.start!, bucket.end!);

class CashChart extends StatefulWidget {
  const CashChart({
    super.key,
    required this.months,
    required this.categories,
    required this.expense,
    required this.masked,
  });

  final List<MonthTotal> months;
  final List<CategoryTotal> categories;
  final int expense;
  final bool masked;

  @override
  State<CashChart> createState() => _CashChartState();
}

class _CashChartState extends State<CashChart> {
  bool _byCategory = false;
  int? _selected;

  @override
  void didUpdateWidget(CashChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.masked ||
        oldWidget.months.firstOrNull?.start !=
            widget.months.firstOrNull?.start ||
        oldWidget.months.lastOrNull?.end != widget.months.lastOrNull?.end ||
        oldWidget.months.lastOrNull?.month != widget.months.lastOrNull?.month ||
        oldWidget.months.length != widget.months.length) {
      _selected = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final scale = _Scale.forBuckets(widget.months);
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: line),
      ),
      padding: const EdgeInsets.fromLTRB(18, 14, 18, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 6,
            children: [
              Text(
                _byCategory ? 'Pengeluaran' : 'Arus kas',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                  color: ink,
                ),
              ),
              PopupMenuButton<bool>(
                tooltip: 'Pilih grafik',
                initialValue: _byCategory,
                position: PopupMenuPosition.under,
                color: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                itemBuilder: (_) => [
                  PopupMenuItem(value: false, child: Text(scale.label)),
                  const PopupMenuItem(value: true, child: Text('Kategori')),
                ],
                onSelected: (value) => setState(() {
                  _byCategory = value;
                  _selected = null;
                }),
                child: Container(
                  margin: const EdgeInsets.symmetric(vertical: 6),
                  padding: const EdgeInsets.fromLTRB(12, 7, 8, 7),
                  decoration: BoxDecoration(
                    color: primary.withValues(alpha: 0.06),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          _byCategory ? 'Kategori' : scale.label,
                          style: const TextStyle(
                            color: primary,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(
                        Icons.keyboard_arrow_down_rounded,
                        color: primary,
                        size: 18,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (_byCategory) ..._breakdown(scale) else ..._cashFlow(scale),
        ],
      ),
    );
  }

  List<Widget> _cashFlow(_Scale scale) {
    final months = widget.months;
    final showYears =
        scale != _Scale.sixMonths &&
        months.first.start!.substring(0, 4) != months.last.end!.substring(0, 4);
    final peak = months.fold(
      0,
      (value, m) => math.max(value, math.max(m.income, m.expense)),
    );
    final step = _gridStep(peak);
    final selected = _selected == null || peak == 0 ? null : months[_selected!];
    return [
      const SizedBox(height: 4),
      const Wrap(
        spacing: 18,
        runSpacing: 4,
        children: [
          _Legend(positive, 'Pemasukan'),
          _Legend(negative, 'Pengeluaran'),
        ],
      ),
      const SizedBox(height: 14),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (peak > 0 && !widget.masked)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: SizedBox(
                height: 146,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (int i = 3; i >= 0; i--)
                      SizedBox(
                        height: 18,
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            _compact(step * i),
                            style: const TextStyle(color: muted, fontSize: 11),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          Expanded(
            child: Stack(
              children: [
                const Positioned(
                  top: 9,
                  left: 0,
                  right: 0,
                  height: 128,
                  child: CustomPaint(painter: _GridPainter()),
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    for (int i = 0; i < months.length; i++)
                      Expanded(
                        child: _bucketColumn(
                          i,
                          step * 3,
                          peak > 0,
                          scale.tick(months[i], showYears: showYears),
                        ),
                      ),
                  ],
                ),
                if (peak == 0)
                  SizedBox(
                    height: 146,
                    child: Center(
                      child: _EmptyChart(
                        scale == _Scale.sixMonths
                            ? 'Belum ada transaksi dalam 6 bulan ini'
                            : 'Belum ada transaksi pada periode ini',
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
      if (selected != null && !widget.masked) ...[
        const Divider(height: 24, color: line),
        Text(
          _bucketLabel(selected),
          style: const TextStyle(color: ink, fontWeight: FontWeight.w700),
        ),
        for (final (label, amount, color) in [
          ('Pemasukan', selected.income, positive),
          ('Pengeluaran', selected.expense, negative),
        ])
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                _Legend(color, label),
                Text(
                  rupiah(amount),
                  style: const TextStyle(
                    color: ink,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
      ],
    ];
  }

  Widget _bucketColumn(int index, int ceiling, bool hasData, String tick) {
    final month = widget.months[index];
    final active = (_selected ?? widget.months.length - 1) == index && hasData;
    final interactive = hasData && !widget.masked;
    final name = _bucketLabel(month);
    return Semantics(
      button: interactive,
      selected: active,
      label: interactive
          ? '$name, pemasukan ${rupiah(month.income)}, pengeluaran ${rupiah(month.expense)}'
          : name,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: interactive
            ? () =>
                  setState(() => _selected = _selected == index ? null : index)
            : null,
        child: ExcludeSemantics(
          child: Column(
            children: [
              const SizedBox(height: 9),
              SizedBox(
                height: 128,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    for (final (value, color) in [
                      (month.income, positive),
                      (month.expense, negative),
                    ])
                      Flexible(
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 250),
                          curve: Curves.easeOutCubic,
                          margin: const EdgeInsets.symmetric(horizontal: 1.5),
                          width: 11,
                          height: value == 0
                              ? 0
                              : math.max(2.0, 128.0 * value / ceiling),
                          decoration: BoxDecoration(
                            color: active
                                ? color
                                : color.withValues(alpha: 0.66),
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(4),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 1),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    tick,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: active ? ink : muted,
                      fontSize: 12,
                      fontWeight: active ? FontWeight.w800 : FontWeight.w500,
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

  List<Widget> _breakdown(_Scale scale) {
    if (widget.expense == 0 || widget.categories.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 64),
          child: _EmptyChart(
            scale == _Scale.sixMonths
                ? 'Belum ada pengeluaran bulan ini'
                : 'Belum ada pengeluaran pada periode ini',
          ),
        ),
      ];
    }
    final parts = widget.categories
        .map(
          (item) => (
            categoryFor('expense', item.category).color,
            item.amount / widget.expense,
          ),
        )
        .toList();
    return [
      const SizedBox(height: 14),
      Center(
        child: CustomPaint(
          painter: _DonutPainter(parts),
          child: SizedBox.square(
            dimension: 146,
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Total',
                      style: TextStyle(color: muted, fontSize: 12),
                    ),
                    Text(
                      widget.masked ? '••••' : rupiah(widget.expense),
                      style: const TextStyle(
                        color: ink,
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
      for (final item in widget.categories) _categoryRow(item),
    ];
  }

  Widget _categoryRow(CategoryTotal item) {
    final category = categoryFor('expense', item.category);
    final percent = 100.0 * item.amount / widget.expense;
    return Padding(
      padding: const EdgeInsets.only(top: 14),
      child: Row(
        children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: category.color.withValues(alpha: 0.1),
            child: Icon(category.icon, color: category.color, size: 17),
          ),
          const SizedBox(width: 10),
          Expanded(
            flex: 10,
            child: Align(
              alignment: Alignment.centerLeft,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  category.label,
                  style: const TextStyle(
                    color: ink,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
          if (!widget.masked)
            Expanded(
              flex: 4,
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    percent < 1 ? '<1%' : '${percent.round()}%',
                    style: const TextStyle(color: muted, fontSize: 12),
                  ),
                ),
              ),
            ),
          const SizedBox(width: 6),
          Expanded(
            flex: 11,
            child: Align(
              alignment: Alignment.centerRight,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  widget.masked ? '••••' : rupiah(item.amount),
                  style: const TextStyle(
                    color: ink,
                    fontWeight: FontWeight.w700,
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

// Three equal intervals, rounded up so the largest bar fits below the top line.
int _gridStep(int peak) {
  if (peak <= 3) return 1;
  final target = peak / 3;
  var unit = 1;
  while (unit * 10 < target) {
    unit *= 10;
  }
  return const [
    1,
    2,
    2.5,
    3,
    4,
    5,
    6,
    8,
    10,
  ].map((n) => (n * unit).ceil()).firstWhere((n) => n >= target);
}

String _compact(int value) {
  for (final (unit, suffix) in [
    (1000000000000, 'T'),
    (1000000000, 'M'),
    (1000000, 'jt'),
    (1000, 'rb'),
  ]) {
    if (value >= unit) {
      final amount = (value / unit).toStringAsFixed(value % unit == 0 ? 0 : 1);
      return '${amount.replaceFirst('.', ',')} $suffix';
    }
  }
  return '$value';
}

class _Legend extends StatelessWidget {
  const _Legend(this.color, this.label);
  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          child: const SizedBox.square(dimension: 8),
        ),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            label,
            style: const TextStyle(
              color: muted,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }
}

class _EmptyChart extends StatelessWidget {
  const _EmptyChart(this.message);
  final String message;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.white,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: const TextStyle(color: muted, fontSize: 13),
        ),
      ),
    );
  }
}

class _GridPainter extends CustomPainter {
  const _GridPainter();
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = line;
    for (int i = 0; i <= 3; i++) {
      final y = i * size.height / 3;
      for (double x = 0; x < size.width; x += 7) {
        canvas.drawLine(
          Offset(x, y),
          Offset(math.min(x + 4, size.width), y),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(_GridPainter oldDelegate) => false;
}

class _DonutPainter extends CustomPainter {
  const _DonutPainter(this.parts);
  final List<(Color, double)> parts;

  @override
  void paint(Canvas canvas, Size size) {
    final circle = (Offset.zero & size).deflate(8);
    final paint = Paint()
      ..strokeWidth = 16
      ..style = PaintingStyle.stroke;
    var start = -math.pi / 2;
    for (final (color, fraction) in parts) {
      final sweep = 2 * math.pi * fraction;
      final gap = parts.length == 1 ? 0.0 : math.min(0.035, sweep / 3);
      canvas.drawArc(
        circle,
        start + gap / 2,
        sweep - gap,
        false,
        paint..color = color,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter oldDelegate) => parts != oldDelegate.parts;
}
