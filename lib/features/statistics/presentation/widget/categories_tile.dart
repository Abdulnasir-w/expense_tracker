import 'package:expense_tracker/core/theme/app_category_icons.dart';
import 'package:expense_tracker/core/utils/currency_formatter.dart';
import 'package:expense_tracker/shared/widgets/category_badge.dart';
import 'package:flutter/material.dart';

class CategoriesTile extends StatelessWidget {
  final String name;
  final String iconKey;
  final Color color;
  final int totalMinor;
  final int count;
  final double percentage;
  final int avgTxnMinor;
  final bool isSelected;
  final VoidCallback onTap;

  const CategoriesTile({
    super.key,
    required this.name,
    required this.iconKey,
    required this.color,
    required this.totalMinor,
    required this.count,
    required this.percentage,
    required this.avgTxnMinor,
    required this.isSelected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final dark = cs.brightness == Brightness.dark;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      child: Material(
        color: dark ? cs.surfaceContainer : cs.surfaceContainerLowest,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(
            color: isSelected ? color : cs.outlineVariant,
            width: isSelected ? 1.8 : 1,
          ),
        ),
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                Row(
                  children: [
                    CategoryBadge(
                      icon: AppCategoryIcons.getIcon(iconKey),
                      color: color,
                      size: 42,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(name,
                              style: tt.titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w800)),
                          Text(
                            '$count ${count == 1 ? 'transaction' : 'transactions'} · avg ${CurrencyFormatter.formatCompact(avgTxnMinor)}',
                            style: tt.bodySmall
                                ?.copyWith(color: cs.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(CurrencyFormatter.format(totalMinor),
                            style: tt.titleSmall
                                ?.copyWith(fontWeight: FontWeight.w800)),
                        Text(
                          '${(percentage * 100).toStringAsFixed(1)}%',
                          style: tt.labelMedium?.copyWith(
                            color: color,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                LinearProgressIndicator(
                  value: percentage,
                  minHeight: 6,
                  borderRadius: BorderRadius.circular(3),
                  backgroundColor: cs.surfaceContainerHighest,
                  valueColor: AlwaysStoppedAnimation<Color>(color),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
