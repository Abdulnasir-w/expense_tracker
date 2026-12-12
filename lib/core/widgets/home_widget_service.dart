import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:home_widget/home_widget.dart';
import 'package:intl/intl.dart';

import '../../features/profile/presentation/controllers/profile_controller.dart';
import '../../features/transactions/presentation/controllers/transaction_controller.dart';
import '../security/app_lock_controller.dart';
import '../storage/app_prefs.dart';
import '../utils/currency_formatter.dart';

/// Keeps the Android home-screen widgets up to date.
///
/// Two widgets (see the Kotlin providers in android/):
///  - Quick add: three buttons that open Quick Add, the scanner, or income.
///  - Summary:   this month's spending, today's spending and what is left.
class HomeWidgetService {
  HomeWidgetService(this._ref);
  final Ref _ref;

  static const summaryWidget = 'SummaryWidgetProvider';
  static const quickAddWidget = 'QuickAddWidgetProvider';
  static const _prefKey = 'widget_show_amounts';

  /// Amounts on a home screen can be seen without unlocking the phone app,
  /// so with app lock on they are hidden until the user opts in.
  bool get showAmounts {
    final stored = _ref.read(appPrefsProvider).box.get(_prefKey);
    if (stored is bool) return stored;
    return !_ref.read(appLockProvider).enabled;
  }

  Future<void> setShowAmounts(bool value) async {
    await _ref.read(appPrefsProvider).box.put(_prefKey, value);
    await refresh();
  }

  Future<void> refresh() async {
    try {
      final txs = _ref.read(transactionControllerProvider).value;
      if (txs == null) return; // still loading; the next change will refresh

      final code = CurrencyFormatter.defaultCode;
      final now = DateTime.now();
      final monthStart = DateTime(now.year, now.month);
      final dayStart = DateTime(now.year, now.month, now.day);

      var month = 0;
      var today = 0;
      for (final t in txs) {
        if (!t.isExpense || t.currencyCode != code) continue;
        if (!t.date.isBefore(monthStart)) month += t.amountMinor;
        if (!t.date.isBefore(dayStart)) today += t.amountMinor;
      }

      final budget =
          _ref.read(profileControllerProvider)?.monthlyBudgetMinor ?? 0;
      final left = budget - month;
      final hidden = !showAmounts;
      String fmt(int v) => CurrencyFormatter.format(v, code);

      final over = budget > 0 && left < 0;
      final percent = (budget > 0 && !hidden)
          ? ((month / budget) * 100).clamp(0, 100).round()
          : 0;

      await HomeWidget.saveWidgetData<String>(
          'w_label', DateFormat('MMMM').format(now));
      await HomeWidget.saveWidgetData<String>(
          'w_spent', hidden ? '••••' : fmt(month));
      await HomeWidget.saveWidgetData<String>(
          'w_today', hidden ? '••••' : fmt(today));
      await HomeWidget.saveWidgetData<String>(
          'w_left_label', budget <= 0 ? 'Budget' : (over ? 'Over by' : 'Left'));
      await HomeWidget.saveWidgetData<String>(
        'w_left',
        budget <= 0
            ? 'Not set'
            : hidden
                ? '••••'
                : fmt(over ? -left : left),
      );
      await HomeWidget.saveWidgetData<String>('w_over', over ? '1' : '0');
      await HomeWidget.saveWidgetData<String>('w_progress', '$percent');
      await HomeWidget.updateWidget(androidName: summaryWidget);
    } catch (e) {
      debugPrint('Widget refresh failed: $e');
    }
  }
}

final homeWidgetServiceProvider =
    Provider<HomeWidgetService>((ref) => HomeWidgetService(ref));

/// Watch this once (the app shell does) so widgets follow every change.
final homeWidgetSyncProvider = Provider<void>((ref) {
  final service = ref.read(homeWidgetServiceProvider);
  Timer? debounce;
  void schedule() {
    debounce?.cancel();
    debounce = Timer(const Duration(milliseconds: 700), service.refresh);
  }

  ref.listen(transactionControllerProvider, (_, __) => schedule());
  ref.listen(profileControllerProvider, (_, __) => schedule());
  ref.onDispose(() => debounce?.cancel());
  schedule();
});
