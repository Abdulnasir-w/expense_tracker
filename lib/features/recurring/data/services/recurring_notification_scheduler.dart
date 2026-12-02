import 'package:expense_tracker/core/notification/notification_service.dart';
import 'package:expense_tracker/features/recurring/domain/utils/recurring_utils.dart';
import 'package:expense_tracker/features/settings/data/notification_setting_store.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../../../core/utils/currency_formatter.dart';
import '../../domain/entities/recurring_rule_entity.dart';

class _Planned {
  _Planned(this.when, this.title, this.body, this.ruleId);
  final tz.TZDateTime when;
  final String title;
  final String body;
  final String ruleId;
}

class RecurringNotificationScheduler {
  RecurringNotificationScheduler(this._service);
  final NotificationService _service;

  static const int occurrencesPerRule = 3;
  static const int maxPending = 40; // keeps room under iOS's 64 limit
  static const int _idBase = 7000000;
  static const int _idEnd = _idBase + 1000;

  Future<void> syncAll(
    List<RecurringRuleEntity> rules,
    NotificationSettings settings,
  ) async {
    await _service.cancelRange(_idBase, _idEnd);
    if (!settings.enabled) return;

    final now = tz.TZDateTime.now(tz.local);
    final planned = <_Planned>[];

    for (final rule in rules) {
      if (!rule.isActive) continue;

      final isExpense = rule.type != 'income';
      final amount =
          CurrencyFormatter.format(rule.amountMinor, rule.currencyCode);

      var due = rule.nextDueDate;
      for (var i = 0; i < occurrencesPerRule; i++) {
        if (rule.endDate != null && due.isAfter(rule.endDate!)) break;

        final dueAt = tz.TZDateTime(tz.local, due.year, due.month, due.day,
            settings.hour, settings.minute);

        if (dueAt.isAfter(now)) {
          planned.add(_Planned(
            dueAt,
            isExpense ? 'Bill due today' : 'Income expected today',
            isExpense
                ? '${rule.title}: $amount is due today. Tap to confirm you paid it.'
                : '${rule.title}: $amount is expected today. Tap to confirm you received it.',
            rule.id,
          ));
        }

        if (settings.reminderDaysBefore > 0) {
          final remindAt =
              dueAt.subtract(Duration(days: settings.reminderDaysBefore));
          if (remindAt.isAfter(now)) {
            final when = settings.reminderDaysBefore == 1
                ? 'tomorrow'
                : 'in ${settings.reminderDaysBefore} days';
            planned.add(_Planned(
              remindAt,
              'Coming up: ${rule.title}',
              '$amount ${isExpense ? 'is due' : 'is expected'} $when.',
              rule.id,
            ));
          }
        }

        due = advanceDueDate(due, rule.frequency, rule.interval);
      }
    }

    planned.sort((a, b) => a.when.compareTo(b.when));
    final toSchedule = planned.take(maxPending).toList();

    for (var i = 0; i < toSchedule.length; i++) {
      final p = toSchedule[i];
      await _service.schedule(
        id: _idBase + i,
        title: p.title,
        body: p.body,
        when: p.when,
        payload: 'bill:${p.ruleId}',
        kind: NotificationKind.bill,
      );
    }
  }
}