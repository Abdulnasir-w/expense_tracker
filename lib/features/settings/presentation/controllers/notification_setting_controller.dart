import 'package:expense_tracker/core/notification/reminder_coordinator.dart';
import 'package:expense_tracker/features/settings/data/notification_setting_store.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../recurring/presentation/controllers/recurring_controller.dart';

/// Overridden in main() with the opened store.
final notificationSettingsStoreProvider =
    Provider<NotificationSettingsStore>((ref) => throw UnimplementedError());

class NotificationSettingsController extends Notifier<NotificationSettings> {
  @override
  NotificationSettings build() =>
      ref.read(notificationSettingsStoreProvider).read();

  Future<void> update(NotificationSettings next) async {
    state = next;
    await ref.read(notificationSettingsStoreProvider).write(next);
    try {
      await ref.read(recurringProvider.notifier).resync(); // bills
      await ref.read(reminderCoordinatorProvider).sync(); // daily + weekly
    } catch (e) {
      debugPrint('Reminder resync failed: $e');
    }
  }
}

final notificationSettingsProvider =
    NotifierProvider<NotificationSettingsController, NotificationSettings>(
  NotificationSettingsController.new,
);
