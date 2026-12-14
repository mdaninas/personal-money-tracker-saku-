import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart';

import 'design.dart' as design;
import 'l10n/generated/app_localizations.dart';

export 'l10n/generated/app_localizations.dart' show AppLocalizations;

extension LocalizedContext on BuildContext {
  AppLocalizations get l10n => AppLocalizations.of(this);
}

extension DisplayStrings on AppLocalizations {
  bool get _yearFirst => localeName == 'ja' || localeName == 'zh';

  String get groupSeparator => localeName == 'id' ? '.' : ',';

  String thousands(int value) =>
      design.thousands(value, separator: groupSeparator);

  String rupiah(int value) =>
      '${value.isNegative ? '−' : ''}Rp${thousands(value.abs())}';

  String yearLabel(int year) => _yearFirst ? '$year年' : '$year';

  String monthName(int month, {bool short = false}) {
    if (_yearFirst) return '$month月';
    return DateFormat(
      short ? 'MMM' : 'MMMM',
      localeName,
    ).format(DateTime(2000, month));
  }

  String monthLabel(String iso, {bool short = false}) {
    final name = monthName(int.parse(iso.substring(5, 7)), short: short);
    if (short) return name;
    final y = iso.substring(0, 4);
    return _yearFirst ? '$y年$name' : '$name $y';
  }

  String dateLabel(String iso, {bool short = false}) {
    final day = int.parse(iso.substring(8));
    if (_yearFirst) return '${monthLabel(iso, short: short)}$day日';
    final pattern = localeName == 'en'
        ? short
              ? 'MMM d'
              : 'MMMM d, yyyy'
        : short
        ? 'd MMM'
        : 'd MMMM yyyy';
    return DateFormat(pattern, localeName).format(DateTime.parse(iso));
  }

  String rangeLabel(String start, String end) {
    final first = dateLabel(start, short: true);
    final last = dateLabel(end, short: true);
    final fromYear = start.substring(0, 4);
    final toYear = end.substring(0, 4);
    final sameMonth = start.substring(0, 7) == end.substring(0, 7);
    final day1 = int.parse(start.substring(8));
    final day2 = int.parse(end.substring(8));
    if (_yearFirst) {
      if (start == end) return dateLabel(start);
      final join = localeName == 'ja' ? '〜' : '至';
      final right = sameMonth
          ? '$day2日'
          : fromYear == toYear
          ? last
          : dateLabel(end);
      return '${dateLabel(start)}$join$right';
    }
    if (localeName == 'en') {
      if (start == end) return '$first, $fromYear';
      if (sameMonth) return '$first–$day2, $toYear';
      if (fromYear == toYear) return '$first – $last, $toYear';
      return '$first, $fromYear – $last, $toYear';
    }
    if (start == end) return '$last $toYear';
    if (sameMonth) return '$day1–$last $toYear';
    if (fromYear == toYear) return '$first – $last $toYear';
    return '$first $fromYear – $last $toYear';
  }

  String category(String id) => switch (id) {
    'salary' => catSalary,
    'bonus' => catBonus,
    'business' => catBusiness,
    'investment' => catInvestment,
    'food' => catFood,
    'transport' => catTransport,
    'shopping' => catShopping,
    'bills' => catBills,
    'health' => catHealth,
    'fun' => catFun,
    'education' => catEducation,
    _ => catOther,
  };

  // Only stable codes cross the Rust FFI boundary. User-visible messages
  // are resolved using the active locale at display time.
  String errorText(String code) => switch (code) {
    'overflow' => overflow,
    'missingEntry' => missingEntry,
    'amountRange' => amountRange,
    'noteTooLong' => noteTooLong,
    'wrongCategory' => wrongCategory,
    'unsupportedVersion' => unsupportedVersion,
    'invalidStoredData' => invalidStoredData,
    'invalidId' => invalidId,
    'incompleteEntry' => incompleteEntry,
    'invalidDate' => invalidDate,
    'invalidMonth' => invalidMonth,
    'missingRange' => missingRange,
    'invalidEntry' => invalidEntry,
    'invalidPath' => invalidPath,
    'summaryFailed' => summaryFailed,
    'emptyRequest' => emptyRequest,
    'internalError' => internalError,
    'readFailed' => readFailed,
    'corruptFile' => corruptFile,
    'writeFailed' => writeFailed,
    'storageUnavailable' => storageUnavailable,
    'processingFailed' => processingFailed,
    'storageFailed' => storageFailed,
    'invalidRange' => invalidRange,
    _ => internalError,
  };
}
