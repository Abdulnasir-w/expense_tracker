import 'package:expense_tracker/core/notification/goal_milestone_service.dart';
import 'package:expense_tracker/core/notification/low_balance_service.dart';
import 'package:expense_tracker/features/budgets/data/service/budget_alert_service.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// One call that runs every "something changed" alert: budgets, low balance
/// and savings-goal milestones. Call after saving a transaction, adding goal
/// funds, and when the app starts or resumes.
class AlertsService {
  AlertsService(this._ref);
  final Ref _ref;

  Future<void> checkAll() async {
    await _ref.read(budgetAlertServiceProvider).check();
    await _ref.read(lowBalanceServiceProvider).check();
    await _ref.read(goalMilestoneServiceProvider).check();
  }
}

final alertsProvider = Provider<AlertsService>((ref) => AlertsService(ref));
