import 'package:expense_tracker/core/theme/app_pallete.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/storage/receipt_store.dart';
import '../../../../core/theme/app_category_icons.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../shared/widgets/category_badge.dart';
import '../../../../shared/widgets/screen_header.dart';
import '../../../accounts/presentation/controllers/accounts_controller.dart';
import '../../../transactions/domain/entities/transaction_entity.dart';
import '../../../transactions/presentation/controllers/transaction_controller.dart';
import '../../../transactions/presentation/screens/transaction_detail_screen.dart';

/// Every transaction of one category inside the period chosen on the
/// Analytics screen, e.g. all "Bills" expenses this month.
class CategoryTransactionsScreen extends ConsumerWidget {
  const CategoryTransactionsScreen({
    super.key,
    required this.categoryId,
    required this.categoryName,
    required this.iconKey,
    required this.colorValue,
    required this.isExpense,
    required this.start,
    required this.rangeLabel,
  });

  final String categoryId;
  final String categoryName;
  final String iconKey;
  final int? colorValue;
  final bool isExpense; // false = income
  final DateTime start;
  final String rangeLabel;

  String _dayLabel(DateTime d) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = DateTime(now.year, now.month, now.day - 1);
    if (d == today) return 'Today';
    if (d == yesterday) return 'Yesterday';
    return DateFormat(d.year == now.year ? 'EEEE, d MMM' : 'd MMM yyyy')
        .format(d);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final pal = context.palette;
    final dark = cs.brightness == Brightness.dark;

    final all = ref.watch(transactionControllerProvider).value ??
        const <TransactionEntity>[];
    final accounts = ref.watch(accountsProvider).value ?? [];
    final accountMap = {for (final a in accounts) a.id: a};

    // Same range and mode as the Analytics screen
    final inRange = all
        .where((t) =>
            (isExpense ? t.isExpense : t.isIncome) &&
            t.date.isAfter(start.subtract(const Duration(seconds: 1))))
        .toList();
    final mine = inRange.where((t) => t.categoryId == categoryId).toList()
      ..sort((a, b) => b.date.compareTo(a.date));

    final total = mine.fold<int>(0, (s, t) => s + t.amountMinor);
    final allTotal = inRange.fold<int>(0, (s, t) => s + t.amountMinor);
    final share = allTotal > 0 ? total / allTotal : 0.0;
    final avg = mine.isEmpty ? 0 : (total / mine.length).round();
    final largest =
        mine.fold<int>(0, (m, t) => t.amountMinor > m ? t.amountMinor : m);

    final color = colorValue != null
        ? Color(colorValue!)
        : (isExpense ? pal.expense : pal.income);
    final typeColor = isExpense ? pal.expense : pal.income;

    // Rows with day headers
    final items = <Object>[];
    DateTime? last;
    for (final t in mine) {
      final d = DateTime(t.date.year, t.date.month, t.date.day);
      if (d != last) {
        items.add(d);
        last = d;
      }
      items.add(t);
    }

    return AppStatusBar(
      child: Scaffold(
        body: Column(
          children: [
            ScreenHeader(
              title: categoryName,
              subtitle:
                  '$rangeLabel · ${mine.length} ${mine.length == 1 ? 'transaction' : 'transactions'}',
              leading: HeaderAction(
                icon: Icons.arrow_back_rounded,
                tooltip: 'Back',
                onTap: () => Navigator.maybePop(context),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(bottom: 32),
                children: [
                  // Summary
                  Container(
                    margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: dark ? 0.16 : 0.12),
                      borderRadius: BorderRadius.circular(26),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            CategoryBadge(
                              icon: AppCategoryIcons.getIcon(iconKey),
                              color: color,
                              size: 52,
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    isExpense
                                        ? 'Total spent'
                                        : 'Total received',
                                    style: tt.labelLarge
                                        ?.copyWith(color: cs.onSurfaceVariant),
                                  ),
                                  FittedBox(
                                    fit: BoxFit.scaleDown,
                                    alignment: Alignment.centerLeft,
                                    child: Text(
                                      CurrencyFormatter.format(total),
                                      style: tt.headlineSmall?.copyWith(
                                        color: typeColor,
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -0.4,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        LinearProgressIndicator(
                          value: share.clamp(0.0, 1.0),
                          minHeight: 8,
                          borderRadius: BorderRadius.circular(4),
                          color: color,
                          backgroundColor: color.withValues(alpha: 0.18),
                        ),
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            '${(share * 100).toStringAsFixed(1)}% of all ${isExpense ? 'spending' : 'income'} in this period',
                            style: tt.bodySmall
                                ?.copyWith(color: cs.onSurfaceVariant),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Quick stats
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    child: Row(
                      children: [
                        _Stat(label: 'Transactions', value: '${mine.length}'),
                        const SizedBox(width: 10),
                        _Stat(
                            label: 'Average',
                            value: CurrencyFormatter.formatCompact(avg)),
                        const SizedBox(width: 10),
                        _Stat(
                            label: 'Largest',
                            value: CurrencyFormatter.formatCompact(largest)),
                      ],
                    ),
                  ),

                  if (mine.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 32, vertical: 48),
                      child: Column(
                        children: [
                          Icon(Icons.receipt_long_rounded,
                              size: 44, color: cs.onSurfaceVariant),
                          const SizedBox(height: 12),
                          Text('No transactions',
                              style: tt.titleMedium
                                  ?.copyWith(fontWeight: FontWeight.w800)),
                          const SizedBox(height: 4),
                          Text('Nothing in this category for $rangeLabel.',
                              textAlign: TextAlign.center,
                              style: tt.bodyMedium
                                  ?.copyWith(color: cs.onSurfaceVariant)),
                        ],
                      ),
                    )
                  else
                    for (final item in items)
                      if (item is DateTime)
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
                          child: Text(
                            _dayLabel(item),
                            style: tt.labelLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        )
                      else
                        _TxnRow(
                          t: item as TransactionEntity,
                          accountName:
                              accountMap[(item).accountId]?.name ?? 'Account',
                          hasReceipt:
                              ref.read(receiptStoreProvider).has((item).id),
                          color: color,
                          iconKey: iconKey,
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

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dark = cs.brightness == Brightness.dark;
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
        decoration: BoxDecoration(
          color: dark ? cs.surfaceContainer : cs.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: cs.outlineVariant),
        ),
        child: Column(
          children: [
            FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(value,
                  style: Theme.of(context)
                      .textTheme
                      .titleSmall
                      ?.copyWith(fontWeight: FontWeight.w800)),
            ),
            const SizedBox(height: 2),
            Text(label,
                style: Theme.of(context)
                    .textTheme
                    .labelSmall
                    ?.copyWith(color: cs.onSurfaceVariant)),
          ],
        ),
      ),
    );
  }
}

class _TxnRow extends StatelessWidget {
  const _TxnRow({
    required this.t,
    required this.accountName,
    required this.hasReceipt,
    required this.color,
    required this.iconKey,
  });

  final TransactionEntity t;
  final String accountName;
  final bool hasReceipt;
  final Color color;
  final String iconKey;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final pal = context.palette;
    final dark = cs.brightness == Brightness.dark;
    final note = (t.note ?? '').trim();

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Material(
        color: dark ? cs.surfaceContainer : cs.surfaceContainerLowest,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: cs.outlineVariant),
        ),
        child: InkWell(
          onTap: () => openTransactionDetails(context, t),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                CategoryBadge(
                  icon: AppCategoryIcons.getIcon(iconKey),
                  color: color,
                  size: 44,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              t.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: tt.titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w700),
                            ),
                          ),
                          if (hasReceipt) ...[
                            const SizedBox(width: 6),
                            Icon(Icons.attach_file_rounded,
                                size: 15, color: cs.primary),
                          ],
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        note.isEmpty ? accountName : '$accountName · $note',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style:
                            tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${t.isIncome ? '+' : '-'}${CurrencyFormatter.format(t.amountMinor, t.currencyCode)}',
                  style: TextStyle(
                    color: t.isIncome ? pal.income : pal.expense,
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
