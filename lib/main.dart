import 'package:expense_tracker/core/di/providers.dart';
import 'package:expense_tracker/core/notification/notification_service.dart';
import 'package:expense_tracker/core/security/app_lock_controller.dart';
import 'package:expense_tracker/core/security/app_lock_store.dart';
import 'package:expense_tracker/core/utils/currency_formatter.dart';
import 'package:expense_tracker/features/settings/data/notification_setting_store.dart';
import 'package:expense_tracker/features/settings/presentation/controllers/notification_setting_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/database/hive_service.dart';
import 'app.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // ── Local database ───────────────────────────────────────────────────────
  await HiveService.init();
  final notificationService = NotificationService();
  await notificationService.init();
  final notifSettingsStore = await NotificationSettingsStore.open();

  CurrencyFormatter.useDeviceLocale();
  final lockStore = await AppLockStore.create();

  runApp(ProviderScope(overrides: [
    notificationServiceProvider.overrideWithValue(notificationService),
    notificationSettingsStoreProvider.overrideWithValue(notifSettingsStore),
    appLockStoreProvider.overrideWithValue(lockStore),

    // ...your other overrides
  ], child: const App()));
}
