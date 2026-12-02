import 'package:expense_tracker/core/theme/app_pallete.dart';
import 'package:expense_tracker/features/transactions/presentation/screens/reciept_viewer_screen.dart';
import 'package:expense_tracker/features/transactions/presentation/widgets/custom_chip.dart';
import 'package:expense_tracker/features/transactions/presentation/widgets/detail_row.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'dart:io';

import '../../../../core/storage/receipt_store.dart';
import '../../../../core/theme/app_category_icons.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../shared/widgets/category_badge.dart';
import '../../../../shared/widgets/screen_header.dart';
import '../../../accounts/presentation/controllers/accounts_controller.dart';
import '../../../categories/presentation/controllers/categories_controller.dart';
import '../../domain/entities/transaction_entity.dart';
import '../controllers/transaction_controller.dart';
import 'transaction_form_screen.dart';

void openTransactionDetails(BuildContext context, TransactionEntity t) {
  Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute(builder: (_) => TransactionDetailScreen(transaction: t)),
  );
}

/// Read-only view of one transaction, with Edit and Delete at the bottom.
class TransactionDetailScreen extends ConsumerStatefulWidget {
  const TransactionDetailScreen({super.key, required this.transaction});
  final TransactionEntity transaction;

  @override
  ConsumerState<TransactionDetailScreen> createState() =>
      _TransactionDetailScreenState();
}

class _TransactionDetailScreenState
    extends ConsumerState<TransactionDetailScreen> {
  late TransactionEntity _last = widget.transaction;

  void _edit() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => TransactionFormScreen(initialTransaction: _last),
      ),
    );
  }

  Future<void> _delete() async {
    final t = _last;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete transaction?'),
        content: Text('"${t.title}" will be removed from your records.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(c).colorScheme.error,
              foregroundColor: Theme.of(c).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;

    final controller = ref.read(transactionControllerProvider.notifier);
    final store = ref.read(receiptStoreProvider);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    await controller.deleteTransaction(t.id);
    navigator.pop();

    messenger.clearSnackBars();
    messenger
        .showSnackBar(
          SnackBar(
            content: Text('Deleted "${t.title}"'),
            duration: const Duration(seconds: 4),
            action: SnackBarAction(
              label: 'UNDO',
              onPressed: () => controller.addTransaction(t),
            ),
          ),
        )
        .closed
        .then((reason) {
      if (reason != SnackBarClosedReason.action) store.removeAll(t.id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final pal = context.palette;
    final dark = cs.brightness == Brightness.dark;

    // Pick up edits as soon as they are saved.
    final all = ref.watch(transactionControllerProvider).value;
    if (all != null) {
      for (final x in all) {
        if (x.id == _last.id) {
          _last = x;
          break;
        }
      }
    }
    final t = _last;

    final categories = ref.watch(categoriesProvider).value ?? [];
    final accounts = ref.watch(accountsProvider).value ?? [];
    final cat = categories.where((c) => c.id == t.categoryId).firstOrNull;
    final acc = accounts.where((a) => a.id == t.accountId).firstOrNull;
    final toAcc = t.toAccountId == null
        ? null
        : accounts.where((a) => a.id == t.toAccountId).firstOrNull;
    final receipts = ref.read(receiptStoreProvider).get(t.id);

    final typeColor =
        t.isIncome ? pal.income : (t.isTransfer ? cs.primary : pal.expense);
    final typeContainer = t.isIncome
        ? pal.incomeContainer
        : (t.isTransfer ? cs.primaryContainer : pal.expenseContainer);
    final typeLabel =
        t.isIncome ? 'Income' : (t.isTransfer ? 'Transfer' : 'Expense');
    final sign = t.isIncome ? '+' : (t.isTransfer ? '' : '-');
    final created = t.createdAt;
    final edited = t.updatedAt.difference(t.createdAt).inMinutes.abs() >= 1;

    return AppStatusBar(
      child: Scaffold(
        body: Column(
          children: [
            ScreenHeader(
              title: 'Transaction',
              subtitle: typeLabel,
              leading: HeaderAction(
                icon: Icons.arrow_back_rounded,
                tooltip: 'Back',
                onTap: () => Navigator.maybePop(context),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  // Hero
                  Container(
                    padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
                    decoration: BoxDecoration(
                      color: typeContainer.withValues(alpha: dark ? 0.55 : 1),
                      borderRadius: BorderRadius.circular(28),
                    ),
                    child: Column(
                      children: [
                        CategoryBadge(
                          icon: t.isTransfer
                              ? Icons.swap_horiz_rounded
                              : AppCategoryIcons.getIcon(cat?.iconKey ??
                                  (t.isIncome ? 'payments' : 'category')),
                          color: t.isTransfer
                              ? cs.primary
                              : (cat != null
                                  ? Color(cat.colorValue)
                                  : typeColor),
                          size: 56,
                        ),
                        const SizedBox(height: 14),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            '$sign${CurrencyFormatter.format(t.amountMinor, t.currencyCode)}',
                            style: tt.displaySmall?.copyWith(
                              color: typeColor,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.5,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          t.title,
                          textAlign: TextAlign.center,
                          style: tt.titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          alignment: WrapAlignment.center,
                          children: [
                            CustomChip(text: typeLabel, color: typeColor),
                            if (t.recurringRuleId != null)
                              CustomChip(
                                  text: 'Recurring',
                                  color: cs.onSurfaceVariant,
                                  icon: Icons.autorenew_rounded),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Details
                  Container(
                    decoration: BoxDecoration(
                      color: dark
                          ? cs.surfaceContainer
                          : cs.surfaceContainerLowest,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: cs.outlineVariant),
                    ),
                    child: Column(
                      children: [
                        if (!t.isTransfer)
                          DetailRow(
                            icon: Icons.category_rounded,
                            label: 'Category',
                            value: cat?.name ?? 'Category',
                          ),
                        if (t.isTransfer) ...[
                          DetailRow(
                            icon: Icons.north_east_rounded,
                            label: 'From',
                            value: acc?.name ?? 'Account',
                          ),
                          DetailRow(
                            icon: Icons.south_west_rounded,
                            label: 'To',
                            value: toAcc?.name ?? 'Account',
                          ),
                        ] else
                          DetailRow(
                            icon: Icons.account_balance_wallet_rounded,
                            label: 'Account',
                            value: acc?.name ?? 'Account',
                          ),
                        DetailRow(
                          icon: Icons.calendar_month_rounded,
                          label: 'Date',
                          value: DateFormat('EEEE, d MMMM yyyy').format(t.date),
                        ),
                        if ((t.note ?? '').trim().isNotEmpty)
                          DetailRow(
                            icon: Icons.notes_rounded,
                            label: 'Note',
                            value: t.note!.trim(),
                            multiline: true,
                          ),
                        DetailRow(
                          icon: Icons.history_rounded,
                          label: 'Added',
                          value:
                              DateFormat('d MMM yyyy, h:mm a').format(created),
                          last: !edited,
                        ),
                        if (edited)
                          DetailRow(
                            icon: Icons.edit_calendar_rounded,
                            label: 'Last edited',
                            value: DateFormat('d MMM yyyy, h:mm a')
                                .format(t.updatedAt),
                            last: true,
                          ),
                      ],
                    ),
                  ),

                  // Receipts
                  if (receipts.isNotEmpty) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 22, 4, 10),
                      child: Text(
                        'Receipts (${receipts.length})',
                        style: tt.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                    ),
                    SizedBox(
                      height: 110,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: receipts.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 10),
                        itemBuilder: (_, i) => GestureDetector(
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => ReceiptViewerScreen(
                                paths: receipts,
                                initialIndex: i,
                              ),
                            ),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(18),
                            child: Image.file(
                              File(receipts[i]),
                              width: 110,
                              height: 110,
                              fit: BoxFit.cover,
                              cacheWidth: 300,
                              errorBuilder: (_, __, ___) => Container(
                                width: 110,
                                height: 110,
                                color: cs.surfaceContainerHigh,
                                child: Icon(Icons.broken_image_outlined,
                                    color: cs.onSurfaceVariant),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),

            // Actions
            Container(
              padding: EdgeInsets.fromLTRB(
                  16, 12, 16, 12 + MediaQuery.paddingOf(context).bottom),
              decoration: BoxDecoration(
                color: cs.surface,
                border: Border(top: BorderSide(color: cs.outlineVariant)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 54,
                      child: OutlinedButton.icon(
                        onPressed: _delete,
                        icon: const Icon(Icons.delete_outline_rounded),
                        label: const Text('Delete'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: cs.error,
                          side: BorderSide(
                              color: cs.error.withValues(alpha: 0.5)),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: SizedBox(
                      height: 54,
                      child: FilledButton.icon(
                        onPressed: _edit,
                        icon: const Icon(Icons.edit_rounded),
                        label: const Text('Edit transaction'),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
