import 'dart:convert';
import 'dart:ffi';
import 'dart:isolate';

import 'package:ffi/ffi.dart';
import 'package:flutter/services.dart';

import 'models.dart';

const _files = MethodChannel('id.sakuku.saku/files');

Future<Book> androidLedger(Json request) async {
  final path = await _files.invokeMethod<String>('ledgerPath');
  if (path == null || path.isEmpty) {
    throw const LedgerError('Penyimpanan perangkat tidak tersedia.');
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
      throw const LedgerError('Data tidak dapat diproses.');
    }
    try {
      final data = jsonDecode(output.toDartString()) as Json;
      if (data['ok'] != true) throw LedgerError(data['error']);
      return Book.fromJson(data);
    } finally {
      free(output);
    }
  } finally {
    malloc.free(input);
  }
}
