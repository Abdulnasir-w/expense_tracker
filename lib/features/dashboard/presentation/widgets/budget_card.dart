import 'package:expense_tracker/core/theme/app_pallete.dart';
import 'package:expense_tracker/core/utils/currency_formatter.dart';
import 'package:expense_tracker/shared/widgets/category_badge.dart';
import 'package:flutter/material.dart';

class BudgetCard extends StatelessWidget {
  const BudgetCard({
    super.key,
    required this.budgetMinor,
    required this.spentMinor,
    required this.hidden,
  });

  final int budgetMinor;
  final int spentMinor;
  final bool hidden;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final pal = context.palette;
    final now = DateTime.now();

    final used = spentMinor / budgetMinor;
    final remaining = budgetMinor - spentMinor;
    final color =
        used >= 1 ? cs.error : (used >= 0.75 ? pal.warning : cs.primary);
    final daysLeft =
        DateUtils.getDaysInMonth(now.year, now.month) - now.day + 1;
    final perDay = remaining > 0 ? (remaining / daysLeft).round() : 0;
    String fmt(int v) => hidden ? '••••' : CurrencyFormatter.format(v);

    return Card(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text('Monthly budget',
                    style:
                        tt.titleSmall?.copyWith(fontWeight: FontWeight.w700)),
                const Spacer(),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    '${(used * 100).round()}% used',
                    style: tt.labelMedium?.copyWith(
                      color: color,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            LinearProgressIndicator(
              value: used.clamp(0.0, 1.0),
              minHeight: 10,
              borderRadius: BorderRadius.circular(5),
              color: color,
              backgroundColor: cs.surfaceContainerHighest,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Text('Spent ${fmt(spentMinor)}',
                    style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant)),
                const Spacer(),
                Text(
                  remaining >= 0
                      ? '${fmt(remaining)} left'
                      : 'Over by ${fmt(-remaining)}',
                  style: tt.bodySmall
                      ?.copyWith(fontWeight: FontWeight.w700, color: color),
                ),
              ],
            ),
            if (remaining > 0 && !hidden) ...[
              const SizedBox(height: 6),
              Text(
                'You can spend about ${CurrencyFormatter.formatCompact(perDay)} a day for the rest of the month',
                style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class BudgetPrompt extends StatelessWidget {
  const BudgetPrompt({super.key, required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Card(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              CategoryBadge(icon: Icons.flag_rounded, color: cs.primary),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Set a monthly budget',
                        style: tt.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w700)),
                    Text(
                      'See how much you can still spend each month',
                      style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}
