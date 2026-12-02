import 'dart:io';

import 'package:expense_tracker/core/storage/app_prefs.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class ReceiptStore {
  ReceiptStore(this._prefs);

  static const maxPerTransaction = 3;
  final AppPrefs _prefs;

  String _key(String txnId) => 'receipts:$txnId';

  List<String> _raw(String txnId) {
    final value = _prefs.box.get(_key(txnId));
    return value is List ? value.whereType<String>().toList() : <String>[];
  }

  /// Receipt paths that still exist on disk.
  List<String> get(String txnId) =>
      _raw(txnId).where((path) => File(path).existsSync()).toList();

  bool has(String txnId) => _raw(txnId).any((path) => File(path).existsSync());

  Future<void> set(String txnId, List<String> paths) async {
    if (paths.isEmpty) {
      await _prefs.box.delete(_key(txnId));
    } else {
      await _prefs.box.put(_key(txnId), paths);
    }
  }

  /// Copies a picked image into app storage and returns the new path.
  Future<String> importFile(String sourcePath) async {
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docs.path, 'receipts'));
    if (!await dir.exists()) await dir.create(recursive: true);
    final name =
        'receipt_${DateTime.now().microsecondsSinceEpoch}${p.extension(sourcePath)}';
    final dest = p.join(dir.path, name);
    await File(sourcePath).copy(dest);
    return dest;
  }

  Future<void> deleteFiles(Iterable<String> paths) async {
    for (final path in paths) {
      final f = File(path);
      if (await f.exists()) await f.delete();
    }
  }

  /// Removes the links and the files for a transaction.
  Future<void> removeAll(String txnId) async {
    final paths = _raw(txnId);
    await _prefs.box.delete(_key(txnId));
    await deleteFiles(paths);
  }
}

final receiptStoreProvider =
    Provider<ReceiptStore>((ref) => ReceiptStore(ref.watch(appPrefsProvider)));
