import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:hive_ce_flutter/hive_flutter.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../backup/drive_backup_service.dart';
import '../di/providers.dart';

/// Permanently deletes everything the app stores on this phone: transactions,
/// accounts, budgets, goals, recurring rules, profile, receipt photos,
/// settings, the PIN and scheduled notifications. Then the app closes, and
/// the next launch is a clean first run.
///
/// Backups you saved elsewhere (Google Drive, files you exported) are not
/// touched. This is also the user's "right to erasure".
class EraseDataService {
  EraseDataService(this._ref);
  final Ref _ref;

  Future<void> eraseEverything() async {
    // 1. Scheduled notifications
    try {
      await _ref.read(notificationServiceProvider).cancelAll();
    } catch (_) {}

    // 2. Google Drive connection (the backups stay in the user's Drive)
    try {
      await _ref.read(driveBackupServiceProvider).signOut();
    } catch (_) {}

    // 3. Files: receipts, profile photos, temporary exports and backups
    try {
      final docs = await getApplicationDocumentsDirectory();
      final receipts = Directory('${docs.path}/receipts');
      if (await receipts.exists()) await receipts.delete(recursive: true);
      for (final f in docs.listSync()) {
        if (f is File && f.uri.pathSegments.last.startsWith('avatar_')) {
          await f.delete();
        }
      }
      final tmp = await getTemporaryDirectory();
      for (final f in tmp.listSync()) {
        final name = f.uri.pathSegments.where((s) => s.isNotEmpty).last;
        if (f is File && name.startsWith('expense_tracker_')) await f.delete();
      }
    } catch (_) {}

    // 4. Preferences and the PIN
    try {
      await (await SharedPreferences.getInstance()).clear();
      await const FlutterSecureStorage().deleteAll();
    } catch (_) {}

    // 5. The database itself (every Hive box)
    await Hive.close();
    await Hive.deleteFromDisk();
  }

  /// Wipes everything and closes the app.
  Future<void> eraseAndExit() async {
    await eraseEverything();
    await SystemNavigator.pop();
  }
}

final eraseDataServiceProvider =
    Provider<EraseDataService>((ref) => EraseDataService(ref));
