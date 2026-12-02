import 'package:expense_tracker/core/di/providers.dart';
import 'package:expense_tracker/core/notification/notification_service.dart';
import 'package:expense_tracker/core/storage/app_prefs.dart';
import 'package:expense_tracker/core/utils/currency_formatter.dart';
import 'package:expense_tracker/features/budgets/presentation/controllers/budgets_controller.dart';
import 'package:expense_tracker/features/categories/presentation/controllers/categories_controller.dart';
import 'package:expense_tracker/features/settings/presentation/controllers/notification_setting_controller.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Fires an immediate notification when a category budget crosses 80% or 100%.
/// Each level is sent once per category per month.
///
/// Call [check] after any change that adds spending (saving a transaction,
/// generating recurring ones).
class BudgetAlertService {
  BudgetAlertService(this._ref);
  final Ref _ref;

  Future<void> check() async {
    try {
      if (!_ref.read(notificationSettingsProvider).budgetAlerts) return;

      final budgets = _ref.read(budgetsProvider).value ?? const [];
      if (budgets.isEmpty) return;
      final spent = _ref.read(categorySpentThisMonthProvider);
      final categories = {
        for (final c in _ref.read(categoriesProvider).value ?? const []) c.id: c
      };
      final box = _ref.read(appPrefsProvider).box;
      final service = _ref.read(notificationServiceProvider);
      final now = DateTime.now();
      final ym = '${now.year}${now.month.toString().padLeft(2, '0')}';

      for (final b in budgets) {
        if (b.limitMinor <= 0 || b.categoryId == null) continue;
        final used = (spent[b.categoryId] ?? 0) as int;
        final ratio = used / b.limitMinor;
        final level = ratio >= 1 ? 100 : (ratio >= 0.8 ? 80 : 0);

        final key = 'budget_alert:${b.categoryId}:$ym';
        final last = (box.get(key, defaultValue: 0) as int);

        if (level > last) {
          final name = categories[b.categoryId]?.name ?? 'A category';
          final limit = CurrencyFormatter.format(b.limitMinor);
          final String title;
          final String body;
          if (level == 100) {
            title = '$name budget exceeded';
            body =
                'You are over by ${CurrencyFormatter.format(used - b.limitMinor)} (limit $limit).';
          } else {
            title = '$name budget at 80%';
            body =
                '${CurrencyFormatter.format(b.limitMinor - used)} left of $limit this month.';
          }
          await service.showNow(
            id: 8000000 + (b.categoryId.hashCode.abs() % 900000),
            title: title,
            body: body,
            payload: 'budget:${b.categoryId}',
            kind: NotificationKind.budget,
          );
          await box.put(key, level);
        } else if (level < last) {
          await box.put(key, level); // spending dropped (edit/delete): re-arm
        }
      }
    } catch (e) {
      debugPrint('Budget alert check failed: $e');
    }
  }
}

final budgetAlertServiceProvider =
    Provider<BudgetAlertService>((ref) => BudgetAlertService(ref));
