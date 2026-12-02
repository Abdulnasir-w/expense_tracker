import 'package:expense_tracker/core/di/providers.dart';
import 'package:expense_tracker/core/notification/notification_service.dart';
import 'package:expense_tracker/core/storage/app_prefs.dart';
import 'package:expense_tracker/core/utils/currency_formatter.dart';
import 'package:expense_tracker/features/goals/domain/goals_controller.dart';
import 'package:expense_tracker/features/settings/presentation/controllers/notification_setting_controller.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Notifies when a savings goal passes 25%, 50%, 75% and 100%.
/// Each milestone is sent once; it re-arms if the amount drops again.
class GoalMilestoneService {
  GoalMilestoneService(this._ref);
  final Ref _ref;

  static const _levels = [25, 50, 75, 100];

  Future<void> check() async {
    try {
      if (!_ref.read(notificationSettingsProvider).goalMilestones) return;

      final goals = _ref.read(goalsProvider);
      if (goals.isEmpty) return;
      final progress = _ref.read(goalProgressProvider);
      final box = _ref.read(appPrefsProvider).box;
      final service = _ref.read(notificationServiceProvider);

      for (final g in goals) {
        if (g.targetMinor <= 0) continue;
        final saved = progress[g.id] ?? 0;
        final pct = saved * 100 ~/ g.targetMinor;
        var level = 0;
        for (final l in _levels) {
          if (pct >= l) level = l;
        }

        final key = 'goal_milestone:${g.id}';
        final last = box.get(key, defaultValue: 0) as int;

        if (level > last) {
          final done = level == 100;
          await service.showNow(
            id: 9200000 + (g.id.hashCode.abs() % 100000),
            title:
                done ? 'Goal reached: ${g.name}' : '${g.name} is $level% there',
            body: done
                ? 'You saved ${CurrencyFormatter.format(g.targetMinor)}. Well done!'
                : '${CurrencyFormatter.format(saved)} of ${CurrencyFormatter.format(g.targetMinor)} saved.',
            payload: 'goal:${g.id}',
            kind: NotificationKind.goal,
          );
          await box.put(key, level);
        } else if (level < last) {
          await box.put(key, level);
        }
      }
    } catch (e) {
      debugPrint('Goal milestone check failed: $e');
    }
  }
}

final goalMilestoneServiceProvider =
    Provider<GoalMilestoneService>((ref) => GoalMilestoneService(ref));
