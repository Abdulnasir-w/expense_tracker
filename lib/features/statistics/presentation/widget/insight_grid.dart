import 'package:expense_tracker/core/theme/app_pallete.dart';
import 'package:expense_tracker/core/utils/currency_formatter.dart';
import 'package:expense_tracker/features/transactions/domain/entities/transaction_entity.dart';
import 'package:expense_tracker/shared/widgets/category_badge.dart';
import 'package:flutter/material.dart';

class InsightsGrid extends StatelessWidget {
  final int avgPerDayMinor;
  final double savingsRate;
  final String topCategoryName;
  final int topCategoryPct;
  final TransactionEntity? maxTxn;

  const InsightsGrid({
    super.key,
    required this.avgPerDayMinor,
    required this.savingsRate,
    required this.topCategoryName,
    required this.topCategoryPct,
    required this.maxTxn,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final pal = context.palette;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: GridView.count(
        crossAxisCount: 2,
        crossAxisSpacing: 12,
        mainAxisSpacing: 12,
        childAspectRatio: 1.55,
        shrinkWrap: true,
        padding: EdgeInsets.zero,
        physics: const NeverScrollableScrollPhysics(),
        children: [
          _MetricCard(
            icon: Icons.calendar_today_rounded,
            color: cs.primary,
            label: 'Daily average',
            value: CurrencyFormatter.format(avgPerDayMinor),
            subtext: 'per day',
          ),
          _MetricCard(
            icon: Icons.pie_chart_rounded,
            color: pal.warning,
            label: 'Top category',
            value: topCategoryName,
            subtext: '$topCategoryPct% of total',
          ),
          _MetricCard(
            icon: Icons.savings_rounded,
            color: pal.income,
            label: 'Savings rate',
            value: '${savingsRate.toStringAsFixed(0)}%',
            subtext: 'of income kept',
          ),
          _MetricCard(
            icon: Icons.local_fire_department_rounded,
            color: pal.expense,
            label: 'Largest entry',
            value: maxTxn != null
                ? CurrencyFormatter.format(maxTxn!.amountMinor)
                : 'N/A',
            subtext: maxTxn != null ? maxTxn!.title : 'No record',
          ),
        ],
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final String value;
  final String subtext;

  const _MetricCard({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
    required this.subtext,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final dark = cs.brightness == Brightness.dark;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: dark ? cs.surfaceContainer : cs.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: cs.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              CategoryBadge(icon: icon, color: color, size: 28),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tt.labelMedium?.copyWith(
                    color: cs.onSurfaceVariant,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              maxLines: 1,
              style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
          ),
          Text(
            subtext,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: tt.bodySmall
                ?.copyWith(fontSize: 11, color: cs.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
