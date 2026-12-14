import 'package:flutter/services.dart';

const _files = MethodChannel('id.sakuku.saku/files');

Future<String?> ledgerPath() => _files.invokeMethod<String>('ledgerPath');

Future<String> readLanguage() async {
  try {
    return await _files.invokeMethod<String>('readLanguage') ?? 'id';
  } on PlatformException {
    return 'id';
  } on MissingPluginException {
    return 'id';
  }
}

Future<void> saveLanguage(String code) =>
    _files.invokeMethod<void>('saveLanguage', code);
