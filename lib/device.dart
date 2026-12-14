import 'package:flutter/services.dart';

import 'currency.dart';

const _files = MethodChannel('id.sakuku.saku/files');

Future<String?> ledgerPath() => _files.invokeMethod<String>('ledgerPath');

Future<Preferences> readPreferences() async {
  const fallback = (language: 'id', currency: Currency.idr);
  try {
    final settings = await _files.invokeMapMethod<String, String?>(
      'readPreferences',
    );
    final suggested = Currency.forLanguage(settings?['language'] ?? 'id');
    final currency = Currency.values.firstWhere(
      (item) => item.code == settings?['currency'],
      orElse: () => suggested,
    );
    return (language: suggested.language, currency: currency);
  } on PlatformException {
    return fallback;
  } on MissingPluginException {
    return fallback;
  }
}

Future<void> savePreferences(Preferences settings) => _files.invokeMethod<void>(
  'savePreferences',
  {'language': settings.language, 'currency': settings.currency.code},
);
