import 'package:expense_tracker/core/theme/app_category_icons.dart';
import 'package:expense_tracker/core/theme/app_pallete.dart';
import 'package:expense_tracker/core/utils/currency_formatter.dart';
import 'package:expense_tracker/core/utils/date_formatter.dart';
import 'package:expense_tracker/features/transactions/domain/entities/transaction_entity.dart';
import 'package:expense_tracker/features/transactions/presentation/screens/transaction_detail_screen.dart';
import 'package:expense_tracker/shared/widgets/category_badge.dart';
import 'package:flutter/material.dart';

class RecentTile extends StatelessWidget {
  const RecentTile({
    super.key,
    required this.transaction,
    required this.categoryName,
    required this.hidden,
    this.hasReceipt = false,
    this.categoryColor,
    this.categoryIcon,
  });

  final bool hasReceipt;

  final TransactionEntity transaction;
  final String categoryName;
  final int? categoryColor;
  final String? categoryIcon;
  final bool hidden;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final pal = context.palette;
    final t = transaction;

    final amountColor =
        t.isIncome ? pal.income : (t.isTransfer ? cs.primary : pal.expense);
    final sign = t.isIncome ? '+' : (t.isTransfer ? '' : '-');
    final badgeColor = t.isTransfer
        ? cs.primary
        : (categoryColor != null ? Color(categoryColor!) : amountColor);
    final amountText = hidden
        ? '••••'
        : '$sign${CurrencyFormatter.format(t.amountMinor, t.currencyCode)}';

    return InkWell(
      onTap: () => Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute(
          builder: (_) => TransactionDetailScreen(transaction: t),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            CategoryBadge(
              icon: t.isTransfer
                  ? Icons.swap_horiz_rounded
                  : AppCategoryIcons.getIcon(
                      categoryIcon ?? (t.isIncome ? 'payments' : 'category')),
              color: badgeColor,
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
                          style: tt.bodyMedium
                              ?.copyWith(fontWeight: FontWeight.w700),
                        ),
                      ),
                      if (hasReceipt) ...[
                        const SizedBox(width: 6),
                        Icon(Icons.attach_file_rounded,
                            size: 14, color: cs.primary),
                      ],
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$categoryName · ${DateFormatter.toRelative(t.date)}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              amountText,
              style: TextStyle(
                color: amountColor,
                fontWeight: FontWeight.w800,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
