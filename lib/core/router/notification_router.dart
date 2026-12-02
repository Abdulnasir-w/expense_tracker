import 'package:expense_tracker/core/di/providers.dart';
import 'package:expense_tracker/core/router/app_router.dart'; // file with appRouterProvider
import 'package:expense_tracker/core/router/app_routes.dart';
import 'package:expense_tracker/features/recurring/presentation/controllers/recurring_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

/// Payload formats:
///   bill:<ruleId>      -> recurring screen (after generating due items)
///   budget:<categoryId>-> budgets screen
///   daily              -> add-expense form
///   weekly             -> analytics tab
///   backup / account / goal:<id> -> backup, accounts, goals screens
///   <ruleId>           -> old format, treated as a bill
Future<void> routeNotification(
  String payload,
  GoRouter router,
  Future<void> Function() processDueRules,
) async {
  if (payload == 'test') return;
  if (payload == 'daily') {
    router.push(AppRoutes.addExpense);
    return;
  }
  if (payload == 'weekly') {
    router.go(AppRoutes.statistics);
    return;
  }
  if (payload.startsWith('budget:')) {
    router.push(AppRoutes.budgets);
    return;
  }
  if (payload == 'backup') {
    router.push(AppRoutes.backup);
    return;
  }
  if (payload == 'account') {
    router.push(AppRoutes.accounts);
    return;
  }
  if (payload.startsWith('goal:')) {
    router.push(AppRoutes.goals);
    return;
  }
  await processDueRules();
  router.push(AppRoutes.recurring);
}

/// Watch this once (the app shell does) so taps while the app is open work.
final notificationTapHandlerProvider = Provider<void>((ref) {
  final service = ref.read(notificationServiceProvider);
  final sub = service.onTap.listen((payload) {
    routeNotification(
      payload,
      ref.read(appRouterProvider),
      () async {
        await ref.read(recurringProvider.notifier).processDueRules();
      },
    );
  });
  ref.onDispose(sub.cancel);
});
