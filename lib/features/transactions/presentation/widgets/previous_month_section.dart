import 'package:expense_tracker/core/theme/app_pallete.dart';
import 'package:expense_tracker/core/utils/currency_formatter.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class MonthStat {
  MonthStat(this.month);
  final DateTime month; // first day of month
  int count = 0;
  int income = 0;
  int expense = 0;
}

class PreviousMonths {
  const PreviousMonths(this.months, this.totalMonths);
  final List<MonthStat> months; // shown cards
  final int totalMonths;
}

class PreviousMonthsSection extends StatelessWidget {
  const PreviousMonthsSection({super.key, 
    required this.data,
    required this.onSelect,
    required this.onShowAll,
  });

  final PreviousMonths data;
  final ValueChanged<DateTime> onSelect;
  final VoidCallback onShowAll;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final pal = context.palette;
    final dark = cs.brightness == Brightness.dark;
    final now = DateTime.now();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 12, 8),
          child: Row(
            children: [
              Expanded(
                child: Text('Previous months',
                    style:
                        tt.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
              ),
              if (data.totalMonths > data.months.length)
                TextButton(onPressed: onShowAll, child: const Text('Show all')),
            ],
          ),
        ),
        for (final m in data.months)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Material(
              color: dark ? cs.surfaceContainer : cs.surfaceContainerLowest,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
                side: BorderSide(color: cs.outlineVariant),
              ),
              child: InkWell(
                onTap: () => onSelect(m.month),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: cs.primaryContainer.withValues(alpha: 0.7),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              DateFormat('MMM').format(m.month).toUpperCase(),
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: cs.onPrimaryContainer,
                              ),
                            ),
                            Text(
                              m.month.year == now.year
                                  ? '${m.month.month}'
                                  : '${m.month.year % 100}',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: cs.onPrimaryContainer,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(DateFormat('MMMM yyyy').format(m.month),
                                style: tt.titleSmall
                                    ?.copyWith(fontWeight: FontWeight.w800)),
                            Text(
                              '${m.count} ${m.count == 1 ? 'transaction' : 'transactions'}',
                              style: tt.bodySmall
                                  ?.copyWith(color: cs.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            '-${CurrencyFormatter.formatCompact(m.expense)}',
                            style: TextStyle(
                              color: pal.expense,
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                            ),
                          ),
                          Text(
                            '+${CurrencyFormatter.formatCompact(m.income)}',
                            style: TextStyle(
                              color: pal.income,
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(width: 4),
                      Icon(Icons.chevron_right_rounded,
                          color: cs.onSurfaceVariant),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}