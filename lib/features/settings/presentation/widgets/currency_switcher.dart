import 'package:expense_tracker/features/accounts/domain/entities/account_entity.dart';
import 'package:expense_tracker/features/accounts/presentation/controllers/accounts_controller.dart';
import 'package:expense_tracker/features/recurring/domain/entities/recurring_rule_entity.dart';
import 'package:expense_tracker/features/recurring/presentation/controllers/recurring_controller.dart';
import 'package:expense_tracker/features/transactions/domain/entities/transaction_entity.dart';
import 'package:expense_tracker/features/transactions/presentation/controllers/transaction_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

Future<void> switchAllCurrency(WidgetRef ref, String code) async {
  final accounts = ref.read(accountsProvider).value ?? const [];
  for (final a in accounts) {
    if (a.currencyCode == code) continue;
    await ref.read(accountsProvider.notifier).updateAccount(
          AccountEntity(
            id: a.id,
            name: a.name,
            type: a.type,
            currencyCode: code,
            initialBalanceMinor: a.initialBalanceMinor,
            colorValue: a.colorValue,
            iconKey: a.iconKey,
            isArchived: a.isArchived,
          ),
        );
  }

  final txs = ref.read(transactionControllerProvider).value ?? const [];
  for (final t in txs) {
    if (t.currencyCode == code) continue;
    await ref.read(transactionControllerProvider.notifier).updateTransaction(
          TransactionEntity(
            id: t.id,
            type: t.type,
            amountMinor: t.amountMinor,
            currencyCode: code,
            categoryId: t.categoryId,
            accountId: t.accountId,
            toAccountId: t.toAccountId,
            date: t.date,
            title: t.title,
            note: t.note,
            createdAt: t.createdAt,
            updatedAt: t.updatedAt,
          ),
        );
  }

  final rules = ref.read(recurringProvider).value ?? const [];
  for (final r in rules) {
    if (r.currencyCode == code) continue;
    await ref.read(recurringProvider.notifier).updateRule(
          RecurringRuleEntity(
            id: r.id,
            type: r.type,
            amountMinor: r.amountMinor,
            currencyCode: code,
            categoryId: r.categoryId,
            accountId: r.accountId,
            title: r.title,
            frequency: r.frequency,
            startDate: r.startDate,
            nextDueDate: r.nextDueDate,
            isActive: r.isActive,
            autoAdd: r.autoAdd,
          ),
        );
  }
}
