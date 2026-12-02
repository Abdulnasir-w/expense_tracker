import 'package:expense_tracker/core/di/providers.dart';
import 'package:expense_tracker/core/notification/notification_service.dart';
import 'package:expense_tracker/core/storage/app_prefs.dart';
import 'package:expense_tracker/core/utils/currency_formatter.dart';
import 'package:expense_tracker/features/accounts/presentation/controllers/accounts_controller.dart';
import 'package:expense_tracker/features/settings/presentation/controllers/notification_setting_controller.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// accountId -> alert threshold in minor units. Stored in the app_prefs box.
class LowBalanceThresholds extends Notifier<Map<String, int>> {
  static const _prefix = 'low_balance:';

  @override
  Map<String, int> build() {
    final box = ref.read(appPrefsProvider).box;
    final out = <String, int>{};
    for (final key in box.keys) {
      if (key is String && key.startsWith(_prefix)) {
        final v = box.get(key);
        if (v is int && v > 0) out[key.substring(_prefix.length)] = v;
      }
    }
    return out;
  }

  Future<void> set(String accountId, int? minor) async {
    final box = ref.read(appPrefsProvider).box;
    final next = Map<String, int>.from(state);
    if (minor == null || minor <= 0) {
      next.remove(accountId);
      await box.delete('$_prefix$accountId');
      await box.delete('low_balance_alerted:$accountId');
    } else {
      next[accountId] = minor;
      await box.put('$_prefix$accountId', minor);
    }
    state = next;
  }
}

final lowBalanceThresholdsProvider =
    NotifierProvider<LowBalanceThresholds, Map<String, int>>(
        LowBalanceThresholds.new);

/// Notifies once when an account drops below its threshold, and re-arms when
/// the balance recovers.
class LowBalanceService {
  LowBalanceService(this._ref);
  final Ref _ref;

  Future<void> check() async {
    try {
      if (!_ref.read(notificationSettingsProvider).lowBalanceAlerts) return;

      final thresholds = _ref.read(lowBalanceThresholdsProvider);
      if (thresholds.isEmpty) return;
      final balances = _ref.read(accountBalancesProvider);
      final accounts = _ref.read(activeAccountsProvider);
      final box = _ref.read(appPrefsProvider).box;
      final service = _ref.read(notificationServiceProvider);

      for (final a in accounts) {
        final limit = thresholds[a.id];
        if (limit == null) continue;
        final balance = (balances[a.id] ?? a.initialBalanceMinor);
        final key = 'low_balance_alerted:${a.id}';
        final alerted = box.get(key) == true;

        if (balance < limit) {
          if (!alerted) {
            await service.showNow(
              id: 9100000 + (a.id.hashCode.abs() % 100000),
              title: 'Low balance: ${a.name}',
              body:
                  'Balance is ${CurrencyFormatter.format(balance, a.currencyCode)}, below your ${CurrencyFormatter.format(limit, a.currencyCode)} alert.',
              payload: 'account',
              kind: NotificationKind.balance,
            );
            await box.put(key, true);
          }
        } else if (alerted) {
          await box.put(key, false);
        }
      }
    } catch (e) {
      debugPrint('Low balance check failed: $e');
    }
  }
}

final lowBalanceServiceProvider =
    Provider<LowBalanceService>((ref) => LowBalanceService(ref));
