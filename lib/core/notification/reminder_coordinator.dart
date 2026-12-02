import 'package:expense_tracker/core/di/providers.dart';
import 'package:expense_tracker/core/notification/notification_service.dart';
import 'package:expense_tracker/core/storage/app_prefs.dart';
import 'package:expense_tracker/features/settings/presentation/controllers/notification_setting_controller.dart';
import 'package:expense_tracker/features/transactions/presentation/controllers/transaction_controller.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart'
    show DateTimeComponents;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart' as tz;

/// Schedules the "log your spending" nudge and the weekly review.
///
/// Daily nudges are scheduled as one-shots for the next 14 days (not as a
/// repeating alarm) so that today's can be skipped once you have already
/// logged something. Call [sync] on app start/resume, after saving a
/// transaction, and when settings change.
class ReminderCoordinator {
  ReminderCoordinator(this._ref);
  final Ref _ref;

  static const int _dailyBase = 7100000;
  static const int _dailyCount = 14;
  static const int _weeklyId = 7200000;
  static const int _backupId = 7300000;

  static const _dailyMessages = <(String, String)>[
    ('Anything to log today?', 'Add today\u2019s spending in a few seconds.'),
    (
      'Quick check-in',
      'Did you buy something today? Log it while you remember.'
    ),
    ('Keep your streak going', 'A minute now keeps your budget accurate.'),
    ('Evening money check', 'Log today\u2019s expenses and income.'),
    (
      'Don\u2019t forget your receipts',
      'Add today\u2019s spending, with a photo if you like.'
    ),
  ];

  Future<void> sync() async {
    final s = _ref.read(notificationSettingsProvider);
    final service = _ref.read(notificationServiceProvider);
    try {
      await _syncDaily(service, s.dailyReminder, s.dailyHour, s.dailyMinute);
      await _syncWeekly(service, s.weeklyReview);
      // ignore: unnecessary_this
      await this._syncBackup(service, s.backupReminder);
    } catch (e) {
      debugPrint('Reminder sync failed: $e');
    }
  }

  bool _loggedToday() {
    final txs = _ref.read(transactionControllerProvider).value ?? const [];
    final now = DateTime.now();
    return txs.any((t) =>
        t.recurringRuleId == null &&
        t.createdAt.year == now.year &&
        t.createdAt.month == now.month &&
        t.createdAt.day == now.day);
  }

  Future<void> _syncDaily(
      NotificationService service, bool on, int hour, int minute) async {
    await service.cancelRange(_dailyBase, _dailyBase + _dailyCount);
    if (!on) return;

    final now = tz.TZDateTime.now(tz.local);
    final logged = _loggedToday();

    for (var i = 0; i < _dailyCount; i++) {
      final when = tz.TZDateTime(
          tz.local, now.year, now.month, now.day + i, hour, minute);
      if (!when.isAfter(now)) continue;
      if (i == 0 && logged) continue; // already logged today: stay quiet

      final msg = _dailyMessages[when.weekday % _dailyMessages.length];
      await service.schedule(
        id: _dailyBase + i,
        title: msg.$1,
        body: msg.$2,
        when: when,
        payload: 'daily',
        kind: NotificationKind.reminder,
      );
    }
  }

  Future<void> _syncWeekly(NotificationService service, bool on) async {
    await service.cancel(_weeklyId);
    if (!on) return;

    // Every Sunday at 19:00.
    final now = tz.TZDateTime.now(tz.local);
    var when = tz.TZDateTime(tz.local, now.year, now.month, now.day, 19, 0);
    while (when.weekday != DateTime.sunday || !when.isAfter(now)) {
      when = when.add(const Duration(days: 1));
    }
    await service.schedule(
      id: _weeklyId,
      title: 'Your weekly review is ready',
      body: 'See where your money went this week.',
      when: when,
      payload: 'weekly',
      kind: NotificationKind.weekly,
      repeat: DateTimeComponents.dayOfWeekAndTime,
    );
  }
}

extension on ReminderCoordinator {
  /// First reminder 30 days after the last backup (or after first use), at
  /// 10:00. It then repeats weekly until a backup is made, which resets it.
  Future<void> _syncBackup(NotificationService service, bool on) async {
    await service.cancel(ReminderCoordinator._backupId);
    if (!on) return;

    final box = _ref.read(appPrefsProvider).box;
    DateTime? read(String k) =>
        DateTime.tryParse((box.get(k) as String?) ?? '');
    final last = read('last_backup_at');
    var first = read('first_run_at');
    if (first == null) {
      first = DateTime.now();
      await box.put('first_run_at', first.toIso8601String());
    }

    final base = last ?? first;
    final target = base.add(const Duration(days: 30));
    final now = tz.TZDateTime.now(tz.local);
    var when =
        tz.TZDateTime(tz.local, target.year, target.month, target.day, 10, 0);
    while (!when.isAfter(now)) {
      when = when.add(const Duration(days: 7)); // keep the same weekday
    }

    await service.schedule(
      id: ReminderCoordinator._backupId,
      title: 'Time to back up your data',
      body: last == null
          ? 'You have not made a backup yet. Your data lives only on this phone.'
          : 'It has been a while since your last backup. It only takes a few seconds.',
      when: when,
      payload: 'backup',
      kind: NotificationKind.backup,
      repeat: DateTimeComponents.dayOfWeekAndTime,
    );
  }
}

final reminderCoordinatorProvider =
    Provider<ReminderCoordinator>((ref) => ReminderCoordinator(ref));
