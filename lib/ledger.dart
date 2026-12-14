import 'dart:convert';
import 'dart:ffi';
import 'dart:isolate';

import 'package:ffi/ffi.dart';

import 'device.dart';
import 'models.dart';

Future<Book> androidLedger(Json request) async {
  final path = await ledgerPath();
  if (path == null || path.isEmpty) {
    throw const LedgerError('storageUnavailable');
  }
  // File I/O and JSON processing run away from the UI thread.
  return Isolate.run(() => runLedger('libsaku.so', path, request));
}

typedef _Call = Pointer<Utf8> Function(Pointer<Utf8>);
typedef _Free = Void Function(Pointer<Utf8>);

Book runLedger(String libraryPath, String ledgerPath, Json request) {
  final lib = DynamicLibrary.open(libraryPath);
  try {
    return _invoke(lib, ledgerPath, request);
  } finally {
    lib.close();
  }
}

Book _invoke(DynamicLibrary lib, String ledgerPath, Json request) {
  final call = lib.lookupFunction<_Call, _Call>('saku_call');
  final free = lib.lookupFunction<_Free, void Function(Pointer<Utf8>)>(
    'saku_free',
  );
  final input = jsonEncode({...request, 'path': ledgerPath}).toNativeUtf8();
  try {
    final output = call(input);
    if (output == nullptr) {
      throw const LedgerError('processingFailed');
    }
    try {
      final data = jsonDecode(output.toDartString()) as Json;
      if (data['ok'] != true) throw LedgerError(data['error']);
      if (data['currency'] != (request['currency'] ?? 'IDR')) {
        throw const LedgerError('processingFailed');
      }
      return Book.fromJson(data);
    } finally {
      free(output);
    }
  } finally {
    malloc.free(input);
  }
}
