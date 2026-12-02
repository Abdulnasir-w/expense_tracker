import 'package:expense_tracker/features/accounts/presentation/controllers/accounts_controller.dart';
import 'package:expense_tracker/features/goals/domain/goals.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/storage/app_prefs.dart';

/// Goals live in the existing app_prefs Hive box as a list of plain maps,
/// so no Hive adapter or code generation is needed.
class GoalsController extends Notifier<List<Goal>> {
  static const _key = 'goals';

  @override
  List<Goal> build() {
    final raw = ref.read(appPrefsProvider).box.get(_key);
    if (raw is! List) return const [];
    return raw
        .whereType<Map>()
        .map((e) => Goal.fromMap(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<void> _persist(List<Goal> goals) async {
    state = goals;
    await ref
        .read(appPrefsProvider)
        .box
        .put(_key, goals.map((g) => g.toMap()).toList());
  }

  Future<void> add(Goal goal) => _persist([...state, goal]);

  Future<void> update(Goal goal) =>
      _persist([for (final g in state) g.id == goal.id ? goal : g]);

  Future<void> delete(String id) =>
      _persist(state.where((g) => g.id != id).toList());

  /// Positive = add funds, negative = withdraw. Never goes below zero.
  Future<void> addFunds(String id, int deltaMinor) => _persist([
        for (final g in state)
          g.id == id
              ? g.copyWith(
                  savedMinor: (g.savedMinor + deltaMinor).clamp(0, 1 << 40))
              : g
      ]);
}

final goalsProvider =
    NotifierProvider<GoalsController, List<Goal>>(GoalsController.new);

/// goalId -> amount saved so far (linked account balance or manual savings).
final goalProgressProvider = Provider<Map<String, int>>((ref) {
  final goals = ref.watch(goalsProvider);
  final balances = ref.watch(accountBalancesProvider);
  return {
    for (final g in goals)
      g.id: g.accountId != null ? (balances[g.accountId] ?? 0) : g.savedMinor,
  };
});
