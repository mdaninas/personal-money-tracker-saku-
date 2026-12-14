import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'design.dart';
import 'models.dart';
import 'strings.dart';

class PeriodPicker extends StatefulWidget {
  const PeriodPicker({super.key, required this.selected, required this.today});
  final Period selected;
  final DateTime today;

  @override
  State<PeriodPicker> createState() => _PeriodPickerState();
}

class _PeriodPickerState extends State<PeriodPicker> {
  late final _today = DateUtils.dateOnly(widget.today);
  late final _month = DateTime.parse('${widget.selected.month}-01');
  late int _year = _month.year;
  late bool _range = widget.selected.isRange;
  late DateTime _start = widget.selected.isRange
      ? DateTime.parse(widget.selected.start!)
      : _month;
  late DateTime _end = widget.selected.isRange
      ? DateTime.parse(widget.selected.end!)
      : DateUtils.isSameMonth(_today, _month)
      ? _today
      : DateTime(_month.year, _month.month + 1, 0);

  Future<void> _pickDate(bool start) async {
    final strings = context.l10n;
    final value = await showDatePicker(
      context: context,
      initialDate: start ? _start : _end,
      firstDate: DateTime(1900),
      lastDate: DateTime(2100, 12, 31),
      currentDate: _today,
      helpText: start ? strings.chooseStart : strings.chooseEnd,
      confirmText: strings.choose,
      cancelText: strings.cancel,
    );
    if (value == null || !mounted) return;
    setState(() {
      if (start) {
        _start = value;
      } else {
        _end = value;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final strings = context.l10n;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22, 10, 22, 22),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              height: 4,
              width: 42,
              decoration: BoxDecoration(
                color: line,
                borderRadius: BorderRadius.circular(4),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: Text(strings.selectPeriod, style: heading)),
                IconButton(
                  tooltip: strings.close,
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(LucideIcons.x, size: 20, color: muted),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: paper,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                children: [
                  _tab(false, strings.monthly),
                  _tab(true, strings.dateRange),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (_range)
              ..._dateControls()
            else ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    tooltip: strings.previousYear,
                    icon: const Icon(LucideIcons.chevronLeft),
                    onPressed: _year > 1900
                        ? () => setState(() => _year--)
                        : null,
                  ),
                  Text(
                    strings.yearLabel(_year),
                    style: heading.copyWith(fontSize: 20),
                  ),
                  IconButton(
                    tooltip: strings.nextYear,
                    icon: const Icon(LucideIcons.chevronRight),
                    onPressed: _year < 2100
                        ? () => setState(() => _year++)
                        : null,
                  ),
                ],
              ),
              const SizedBox(height: 8),
              for (int row = 0; row < 4; row++)
                Row(
                  children: [
                    for (int col = 1; col <= 3; col++)
                      _monthButton(row * 3 + col),
                  ],
                ),
              const SizedBox(height: 10),
              TextButton.icon(
                icon: const Icon(LucideIcons.calendarDays, size: 18),
                onPressed: () =>
                    Navigator.pop(context, monthly(isoMonth(_today))),
                label: Text(strings.thisMonth),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _tab(bool range, String title) {
    final active = range == _range;
    return Expanded(
      child: Semantics(
        selected: active,
        child: TextButton(
          onPressed: () => setState(() => _range = range),
          style: TextButton.styleFrom(
            backgroundColor: active ? Colors.white : Colors.transparent,
            foregroundColor: active ? primary : muted,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            minimumSize: const Size(0, 44),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            padding: const EdgeInsets.symmetric(horizontal: 6),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              title,
              style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _dateControls() {
    final strings = context.l10n;
    final valid = !_end.isBefore(_start);
    final count =
        DateTime.utc(_end.year, _end.month, _end.day)
            .difference(DateTime.utc(_start.year, _start.month, _start.day))
            .inDays +
        1;
    return [
      const SizedBox(height: 8),
      Row(
        children: [
          _dateButton(true),
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 8),
            child: Icon(LucideIcons.arrowRight, size: 16, color: muted),
          ),
          _dateButton(false),
        ],
      ),
      const SizedBox(height: 14),
      Row(
        children: [
          _shortcut(1, strings.today, 8),
          const SizedBox(width: 7),
          _shortcut(7, strings.lastSeven, 13),
          const SizedBox(width: 7),
          _shortcut(30, strings.lastThirty, 14),
        ],
      ),
      const SizedBox(height: 22),
      if (valid)
        Row(
          children: [
            const Icon(LucideIcons.calendarDays, color: primary, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                strings.rangeLabel(isoDate(_start), isoDate(_end)),
                style: label,
              ),
            ),
            const SizedBox(width: 8),
            Text(strings.dayCount(count), style: detail),
          ],
        )
      else
        Text(
          strings.invalidRange,
          style: const TextStyle(color: redText, fontWeight: FontWeight.w600),
        ),
      const SizedBox(height: 18),
      FilledButton(
        onPressed: valid
            ? () => Navigator.pop(
                context,
                dateRange(isoDate(_start), isoDate(_end)),
              )
            : null,
        style: FilledButton.styleFrom(
          minimumSize: const Size.fromHeight(52),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
        ),
        child: Text(
          strings.apply,
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
        ),
      ),
    ];
  }

  Widget _dateButton(bool start) {
    final strings = context.l10n;
    final value = isoDate(start ? _start : _end);
    return Expanded(
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: line),
        ),
        child: InkWell(
          key: ValueKey(start ? 'range-start' : 'range-end'),
          onTap: () => _pickDate(start),
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: FittedBox(
                        alignment: Alignment.centerLeft,
                        fit: BoxFit.scaleDown,
                        child: Text(
                          start ? strings.startDate : strings.endDate,
                          style: detail,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(
                      LucideIcons.calendarDays,
                      size: 15,
                      color: primary,
                    ),
                  ],
                ),
                const SizedBox(height: 7),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    strings.rangeLabel(value, value),
                    style: label.copyWith(fontSize: 16),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _shortcut(int days, String title, int flex) {
    final first = DateUtils.addDaysToDate(_today, 1 - days);
    final selected = _start == first && _end == _today;
    return Expanded(
      flex: flex,
      child: Semantics(
        selected: selected,
        child: TextButton(
          onPressed: () => setState(() {
            _start = first;
            _end = _today;
          }),
          style: TextButton.styleFrom(
            backgroundColor: selected ? lilac : paper,
            foregroundColor: selected ? primary : ink,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            minimumSize: const Size(0, 38),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              title,
              style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
            ),
          ),
        ),
      ),
    );
  }

  Widget _monthButton(int number) {
    final month = isoMonth(DateTime(_year, number));
    final selected = month == widget.selected.month;
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.all(4),
        child: Semantics(
          selected: selected,
          child: TextButton(
            onPressed: () => Navigator.pop(context, monthly(month)),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
              foregroundColor: selected ? Colors.white : ink,
              backgroundColor: selected ? primary : paper,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(context.l10n.monthName(number)),
            ),
          ),
        ),
      ),
    );
  }
}
