import 'dart:math' as math;

import 'package:expense_tracker/core/theme/app_pallete.dart';
import 'package:expense_tracker/core/utils/currency_formatter.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class WeekCard extends StatelessWidget {
  const WeekCard({
    super.key,
    required this.days,
    required this.total,
    required this.prevTotal,
    required this.hidden,
  });

  final List<int> days;
  final int total;
  final int prevTotal;
  final bool hidden;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final pal = context.palette;
    final maxV = days.fold<int>(0, math.max);
    final now = DateTime.now();

    final int? pct = prevTotal > 0
        ? (((total - prevTotal) / prevTotal) * 100).round()
        : null;
    final up = (pct ?? 0) > 0;
    final deltaColor = up ? pal.expense : pal.income;

    return Card(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Spent in the last 7 days',
                          style: tt.labelLarge
                              ?.copyWith(color: cs.onSurfaceVariant)),
                      const SizedBox(height: 2),
                      Text(
                        hidden ? '••••••' : CurrencyFormatter.format(total),
                        style: tt.titleLarge
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                    ],
                  ),
                ),
                if (pct != null && pct != 0)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: deltaColor.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          up
                              ? Icons.arrow_upward_rounded
                              : Icons.arrow_downward_rounded,
                          size: 13,
                          color: deltaColor,
                        ),
                        const SizedBox(width: 3),
                        Text(
                          '${pct.abs()}% vs last week',
                          style: tt.labelSmall?.copyWith(
                            color: deltaColor,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 92,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: List.generate(7, (i) {
                  final v = days[i];
                  final ratio = maxV > 0 ? v / maxV : 0.0;
                  final isToday = i == 6;
                  final date = now.subtract(Duration(days: 6 - i));
                  final label = DateFormat('E').format(date).substring(0, 1);
                  return Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      child: Column(
                        children: [
                          Expanded(
                            child: Align(
                              alignment: Alignment.bottomCenter,
                              child: FractionallySizedBox(
                                heightFactor: math.max(ratio, 0.07),
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: isToday
                                        ? cs.primary
                                        : cs.primary.withValues(alpha: 0.28),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            label,
                            style: tt.labelSmall?.copyWith(
                              fontWeight:
                                  isToday ? FontWeight.w800 : FontWeight.w500,
                              color: isToday ? cs.primary : cs.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
