import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'currency.dart';
import 'design.dart';
import 'strings.dart';

const languageNames = {
  'id': 'Bahasa Indonesia',
  'en': 'English',
  'ja': '日本語',
  'zh': '简体中文',
};

class LanguageButton extends StatelessWidget {
  const LanguageButton({super.key, required this.onChanged});
  final Future<void> Function(Preferences)? onChanged;

  Future<void> _pick(BuildContext context) async {
    FocusScope.of(context).unfocus();
    final current = (
      language: Localizations.localeOf(context).languageCode,
      currency: context.currency,
    );
    final selected = await showModalBottomSheet<Preferences>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (_) => _PreferencesSheet(initial: current),
    );
    if (selected == null || selected == current || !context.mounted) return;
    try {
      await onChanged?.call(selected);
    } on Exception {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(context.l10n.settingsSaveError)));
      }
    }
  }

  @override
  Widget build(BuildContext context) => IconButton.outlined(
    key: const ValueKey('pick-language'),
    tooltip: context.l10n.languageCurrency,
    style: IconButton.styleFrom(
      backgroundColor: Colors.white,
      foregroundColor: primary,
      side: const BorderSide(color: line),
      minimumSize: const Size.square(44),
    ),
    icon: const Icon(LucideIcons.languages, size: 20),
    onPressed: onChanged == null ? null : () => _pick(context),
  );
}

class _PreferencesSheet extends StatefulWidget {
  const _PreferencesSheet({required this.initial});
  final Preferences initial;

  @override
  State<_PreferencesSheet> createState() => _PreferencesSheetState();
}

class _PreferencesSheetState extends State<_PreferencesSheet> {
  late String language = widget.initial.language;
  late Currency currency = widget.initial.currency;

  @override
  Widget build(BuildContext context) {
    final d = context.l10n;
    String name(Currency item) => switch (item) {
      Currency.idr => d.rupiahName,
      Currency.usd => d.dollarName,
      Currency.jpy => d.yenName,
      Currency.cny => d.yuanName,
    };

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(d.languageCurrency, style: heading)),
                IconButton(
                  tooltip: d.close,
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(LucideIcons.x, size: 20, color: muted),
                ),
              ],
            ),
            const SizedBox(height: 8),
            for (final entry in languageNames.entries)
              ListTile(
                key: ValueKey('language-${entry.key}'),
                selected: language == entry.key,
                selectedTileColor: lilac,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
                title: Text(entry.value, locale: Locale(entry.key)),
                titleTextStyle: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
                trailing: language == entry.key
                    ? const Icon(LucideIcons.check, color: primary, size: 20)
                    : null,
                onTap: () => setState(() {
                  language = entry.key;
                  currency = Currency.forLanguage(language);
                }),
              ),
            const SizedBox(height: 18),
            Text(
              '${d.currency} · ${name(currency)} (${currency.symbol})',
              style: label,
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                for (final item in Currency.values) ...[
                  if (item != Currency.values.first) const SizedBox(width: 6),
                  Expanded(
                    child: Semantics(
                      selected: currency == item,
                      label: name(item),
                      child: TextButton(
                        key: ValueKey('currency-${item.code}'),
                        style: TextButton.styleFrom(
                          backgroundColor: currency == item ? lilac : paper,
                          foregroundColor: currency == item ? primary : muted,
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: () => setState(() => currency = item),
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            item.code,
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 10),
            Text(d.currencyHint, style: detail.copyWith(height: 1.5)),
            const SizedBox(height: 18),
            FilledButton(
              key: const ValueKey('apply-settings'),
              style: FilledButton.styleFrom(
                minimumSize: const Size.fromHeight(52),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              onPressed: () => Navigator.pop(context, (
                language: language,
                currency: currency,
              )),
              child: Text(d.apply),
            ),
          ],
        ),
      ),
    );
  }
}
