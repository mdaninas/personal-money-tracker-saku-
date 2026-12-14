import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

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
  final Future<void> Function(String) onChanged;

  Future<void> _pick(BuildContext context) async {
    FocusScope.of(context).unfocus();
    final current = Localizations.localeOf(context).languageCode;
    final code = await showModalBottomSheet<String>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(child: Text(context.l10n.language, style: heading)),
                  IconButton(
                    tooltip: context.l10n.close,
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(LucideIcons.x, size: 20, color: muted),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              for (final entry in languageNames.entries)
                ListTile(
                  key: ValueKey('language-${entry.key}'),
                  selected: current == entry.key,
                  selectedTileColor: lilac,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                  ),
                  title: Text(entry.value, locale: Locale(entry.key)),
                  titleTextStyle: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                  ),
                  trailing: current == entry.key
                      ? const Icon(LucideIcons.check, color: primary, size: 20)
                      : null,
                  onTap: () => Navigator.pop(context, entry.key),
                ),
            ],
          ),
        ),
      ),
    );
    if (code == null || code == current || !context.mounted) return;
    try {
      await onChanged(code);
    } on Exception {
      if (context.mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(context.l10n.languageSaveError)));
      }
    }
  }

  @override
  Widget build(BuildContext context) => IconButton.outlined(
    key: const ValueKey('pick-language'),
    tooltip: context.l10n.language,
    style: IconButton.styleFrom(
      backgroundColor: Colors.white,
      foregroundColor: primary,
      side: const BorderSide(color: line),
      minimumSize: const Size.square(44),
    ),
    icon: const Icon(LucideIcons.languages, size: 20),
    onPressed: () => _pick(context),
  );
}
