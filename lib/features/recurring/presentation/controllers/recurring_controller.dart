import 'dart:async';

import 'package:expense_tracker/core/storage/app_prefs.dart';
import 'package:expense_tracker/features/recurring/domain/utils/recurring_utils.dart';
import 'package:expense_tracker/features/settings/presentation/controllers/notification_setting_controller.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/di/providers.dart';
import '../../domain/entities/recurring_rule_entity.dart';
import '../../../transactions/domain/entities/transaction_entity.dart';
import '../../../transactions/presentation/controllers/transaction_controller.dart';

/// A recurring item whose due date has arrived and is waiting for the user
/// to say whether it was paid (or received).
class DueBill {
  DueBill(this.rule);
  final RecurringRuleEntity rule;

  DateTime get dueDate => rule.nextDueDate;

  int get daysOverdue {
    final now = DateTime.now();
    final a = DateTime.utc(now.year, now.month, now.day);
    final b = DateTime.utc(dueDate.year, dueDate.month, dueDate.day);
    return a.difference(b).inDays;
  }
}

class RecurringController extends AsyncNotifier<List<RecurringRuleEntity>> {
  static const _migratedKey = 'recurring_confirm_migrated';

  @override
  Future<List<RecurringRuleEntity>> build() async {
    var rules = await ref.read(recurringRepositoryProvider).getRules();
    rules = await _migrateToConfirm(rules);
    unawaited(_sync(rules));
    return rules;
  }

  /// Older rules were all saved with autoAdd = true, which silently recorded
  /// payments. One time only, switch them to "ask me first".
  Future<List<RecurringRuleEntity>> _migrateToConfirm(
      List<RecurringRuleEntity> rules) async {
    final box = ref.read(appPrefsProvider).box;
    if (box.get(_migratedKey) == true) return rules;
    final repo = ref.read(recurringRepositoryProvider);
    for (final r in rules) {
      if (r.autoAdd) await repo.updateRule(_copy(r, autoAdd: false));
    }
    await box.put(_migratedKey, true);
    return repo.getRules();
  }

  Future<void> _sync(List<RecurringRuleEntity> rules) async {
    try {
      final settings = ref.read(notificationSettingsProvider);
      await ref
          .read(recurringNotificationSchedulerProvider)
          .syncAll(rules, settings);
    } catch (e) {
      debugPrint('Notification sync failed: $e');
    }
  }

  /// Called when notification settings change.
  Future<void> resync() async {
    final rules = await ref.read(recurringRepositoryProvider).getRules();
    await _sync(rules);
  }

  Future<void> _mutate(Future<void> Function() action) async {
    state = const AsyncLoading();
    state = await AsyncValue.guard(() async {
      await action();
      final rules = await ref.read(recurringRepositoryProvider).getRules();
      await _sync(rules);
      return rules;
    });
  }

  /// Refreshes without the loading flicker, so open sheets keep their data.
  Future<void> _refresh() async {
    final rules = await ref.read(recurringRepositoryProvider).getRules();
    state = AsyncData(rules);
    unawaited(_sync(rules));
  }

  Future<void> addRule(RecurringRuleEntity rule) =>
      _mutate(() => ref.read(recurringRepositoryProvider).addRule(rule));

  Future<void> updateRule(RecurringRuleEntity rule) =>
      _mutate(() => ref.read(recurringRepositoryProvider).updateRule(rule));

  Future<void> deleteRule(String id) =>
      _mutate(() => ref.read(recurringRepositoryProvider).deleteRule(id));

  Future<void> toggleRuleActive(RecurringRuleEntity rule) async {
    await updateRule(_copy(rule, isActive: !rule.isActive));
  }

  RecurringRuleEntity _copy(
    RecurringRuleEntity r, {
    bool? isActive,
    bool? autoAdd,
    DateTime? nextDueDate,
  }) {
    return RecurringRuleEntity(
      id: r.id,
      type: r.type,
      amountMinor: r.amountMinor,
      currencyCode: r.currencyCode,
      categoryId: r.categoryId,
      accountId: r.accountId,
      toAccountId: r.toAccountId,
      title: r.title,
      note: r.note,
      frequency: r.frequency,
      interval: r.interval,
      startDate: r.startDate,
      endDate: r.endDate,
      nextDueDate: nextDueDate ?? r.nextDueDate,
      isActive: isActive ?? r.isActive,
      autoAdd: autoAdd ?? r.autoAdd,
    );
  }

  Future<void> _createTransaction(
      RecurringRuleEntity rule, DateTime date, int amountMinor) async {
    final typeEnum = switch (rule.type) {
      'income' => TransactionType.income,
      'transfer' => TransactionType.transfer,
      _ => TransactionType.expense,
    };

    await ref.read(transactionControllerProvider.notifier).addTransaction(
          TransactionEntity(
            id: const Uuid().v4(),
            type: typeEnum,
            amountMinor: amountMinor,
            currencyCode: rule.currencyCode,
            categoryId: rule.categoryId,
            accountId: rule.accountId,
            toAccountId: rule.toAccountId,
            date: date,
            title: rule.title,
            note: rule.note != null
                ? '${rule.note} (Recurring)'
                : 'Recurring bill',
            recurringRuleId: rule.id,
            createdAt: DateTime.now(),
            updatedAt: DateTime.now(),
          ),
        );
  }

  Future<void> _advance(RecurringRuleEntity rule) async {
    final next =
        advanceDueDate(rule.nextDueDate, rule.frequency, rule.interval);
    ref.read(appPrefsProvider).box.delete('recurring_snooze:${rule.id}');
    final finished = rule.endDate != null && next.isAfter(rule.endDate!);
    await ref.read(recurringRepositoryProvider).updateRule(
          _copy(rule, nextDueDate: next, isActive: finished ? false : null),
        );
    await _refresh();
  }

  // ───────────────────────── user confirmation ─────────────────────────

  /// "Yes, I paid / received it": records the transaction (dated on the due
  /// date) and moves the rule to its next due date.
  Future<void> confirmPaid(RecurringRuleEntity rule, {int? amountMinor}) async {
    // Paid before the due date: record today. Paid late: keep the due date so
    // monthly totals stay on the right month.
    final now = DateTime.now();
    final date = rule.nextDueDate.isAfter(now) ? now : rule.nextDueDate;
    await _createTransaction(rule, date, amountMinor ?? rule.amountMinor);
    await _advance(rule);
  }

  /// "Skip this one": nothing is recorded, the rule moves on.
  Future<void> skip(RecurringRuleEntity rule) => _advance(rule);

  /// "Not yet": stop pestering until tomorrow (no pop-up, no banner).
  /// The bill stays unpaid and can still be paid any time from Home >
  /// Upcoming bills or from the bill's details screen.
  void snooze(RecurringRuleEntity rule) {
    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    ref
        .read(appPrefsProvider)
        .box
        .put('recurring_snooze:${rule.id}', tomorrow.toIso8601String());
    ref.read(snoozeTickProvider.notifier).bump();
  }

  /// Only for rules the user explicitly set to "add automatically".
  /// Everything else waits for confirmation (see [dueBillsProvider]).
  Future<int> processDueRules() async {
    final rules = await ref.read(recurringRepositoryProvider).getRules();
    final now = DateTime.now();
    var created = 0;

    for (final rule in rules) {
      if (!rule.isActive || !rule.autoAdd) continue;
      if (rule.endDate != null && now.isAfter(rule.endDate!)) continue;

      var currentDue = rule.nextDueDate;
      var modified = false;

      while (!currentDue.isAfter(now)) {
        if (rule.endDate != null && currentDue.isAfter(rule.endDate!)) break;
        await _createTransaction(rule, currentDue, rule.amountMinor);
        created++;
        modified = true;
        currentDue = advanceDueDate(currentDue, rule.frequency, rule.interval);
      }

      if (modified) {
        await ref
            .read(recurringRepositoryProvider)
            .updateRule(_copy(rule, nextDueDate: currentDue));
      }
    }

    if (created > 0) await _refresh();
    return created;
  }
}

final recurringProvider =
    AsyncNotifierProvider<RecurringController, List<RecurringRuleEntity>>(
  RecurringController.new,
);

class SnoozeTick extends Notifier<int> {
  @override
  int build() => 0;
  void bump() => state++;
}

final snoozeTickProvider = NotifierProvider<SnoozeTick, int>(SnoozeTick.new);

/// Rules that are due today or overdue, not snoozed, and not set to
/// auto-add. These are the ones the user must confirm.
final dueBillsProvider = Provider<List<DueBill>>((ref) {
  ref.watch(snoozeTickProvider);
  final rules = ref.watch(recurringProvider).value ?? const [];
  final box = ref.read(appPrefsProvider).box;
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);

  final out = <DueBill>[];
  for (final r in rules) {
    if (!r.isActive || r.autoAdd) continue;
    final due =
        DateTime(r.nextDueDate.year, r.nextDueDate.month, r.nextDueDate.day);
    if (due.isAfter(today)) continue;
    if (r.endDate != null && r.nextDueDate.isAfter(r.endDate!)) continue;
    final snoozedUntil = DateTime.tryParse(
        (box.get('recurring_snooze:${r.id}') as String?) ?? '');
    if (snoozedUntil != null && snoozedUntil.isAfter(today)) continue;
    out.add(DueBill(r));
  }
  out.sort((a, b) => a.dueDate.compareTo(b.dueDate));
  return out;
});
