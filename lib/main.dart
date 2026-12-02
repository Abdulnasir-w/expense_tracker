import 'package:expense_tracker/core/di/providers.dart';
import 'package:expense_tracker/core/notification/notification_service.dart';
import 'package:expense_tracker/features/settings/data/notification_setting_store.dart';
import 'package:expense_tracker/features/settings/presentation/controllers/notification_setting_controller.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'core/database/hive_service.dart';
import 'app.dart';

// NOTE: Once Firebase project is created, uncomment the lines below
// and run `flutterfire configure` to generate firebase_options.dart.
//
// import 'package:firebase_core/firebase_core.dart';
// import 'package:firebase_crashlytics/firebase_crashlytics.dart';
// import 'firebase_options.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // ── Local database ───────────────────────────────────────────────────────
  await HiveService.init();
  final notificationService = NotificationService();
  await notificationService.init();
  final notifSettingsStore = await NotificationSettingsStore.open();

  // ── Firebase initialization (enable when firebase_options.dart exists) ──
  // await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
  // FlutterError.onError = FirebaseCrashlytics.instance.recordFlutterFatalError;
  // PlatformDispatcher.instance.onError = (error, stack) {
  //   FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);
  //   return true;
  // };

  runApp(ProviderScope(overrides: [
    notificationServiceProvider.overrideWithValue(notificationService),
    notificationSettingsStoreProvider.overrideWithValue(notifSettingsStore),

    // ...your other overrides
  ], child: const App()));
}
