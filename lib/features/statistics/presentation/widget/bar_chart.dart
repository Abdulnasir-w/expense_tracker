import 'dart:math' as math;

import 'package:expense_tracker/core/utils/currency_formatter.dart';
import 'package:expense_tracker/features/statistics/presentation/screens/statistics_screen.dart';
import 'package:expense_tracker/features/transactions/domain/entities/transaction_entity.dart';
import 'package:flutter/material.dart';

class _BarData {
  final String label;
  final int amountMinor;
  const _BarData({required this.label, required this.amountMinor});
}

class BarChart extends StatefulWidget {
  final List<TransactionEntity> transactions;
  final AnalyticsTimeRange timeRange;
  final DateTime now;

  const BarChart({
    super.key,
    required this.transactions,
    required this.timeRange,
    required this.now,
  });

  @override
  State<BarChart> createState() => _BarChartState();
}

class _BarChartState extends State<BarChart> {
  int? _selected;

  @override
  void didUpdateWidget(covariant BarChart old) {
    super.didUpdateWidget(old);
    if (old.timeRange != widget.timeRange) _selected = null;
  }

  int _sum(Iterable<TransactionEntity> it) =>
      it.fold<int>(0, (s, t) => s + t.amountMinor);

  List<_BarData> _computeBars() {
    final tx = widget.transactions;
    final now = widget.now;
    const wd = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const mn = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec'
    ];

    switch (widget.timeRange) {
      case AnalyticsTimeRange.week:
        return [
          for (var i = 6; i >= 0; i--)
            () {
              final target = now.subtract(Duration(days: i));
              return _BarData(
                label: wd[(target.weekday - 1) % 7],
                amountMinor: _sum(tx.where((t) =>
                    t.date.year == target.year &&
                    t.date.month == target.month &&
                    t.date.day == target.day)),
              );
            }(),
        ];

      case AnalyticsTimeRange.month:
        return [
          _BarData(
              label: '1–7',
              amountMinor: _sum(tx.where((t) => t.date.day <= 7))),
          _BarData(
              label: '8–14',
              amountMinor:
                  _sum(tx.where((t) => t.date.day >= 8 && t.date.day <= 14))),
          _BarData(
              label: '15–21',
              amountMinor:
                  _sum(tx.where((t) => t.date.day >= 15 && t.date.day <= 21))),
          _BarData(
              label: '22+',
              amountMinor: _sum(tx.where((t) => t.date.day >= 22))),
        ];

      case AnalyticsTimeRange.year:
      case AnalyticsTimeRange.all:
        return [
          for (var i = 5; i >= 0; i--)
            () {
              final m = DateTime(now.year, now.month - i, 1);
              return _BarData(
                label: mn[(m.month - 1) % 12],
                amountMinor: _sum(tx.where(
                    (t) => t.date.year == m.year && t.date.month == m.month)),
              );
            }(),
        ];
    }
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final bars = _computeBars();
    final maxVal = bars.fold<int>(0, (m, b) => math.max(m, b.amountMinor));
    final maxIndex = bars.indexWhere((b) => b.amountMinor == maxVal);
    final active = (_selected != null && _selected! < bars.length)
        ? _selected!
        : (maxVal > 0 ? maxIndex : -1);

    return Column(
      children: [
        SizedBox(
          height: 150,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: List.generate(bars.length, (i) {
              final b = bars[i];
              final ratio =
                  maxVal > 0 ? (b.amountMinor / maxVal).clamp(0.05, 1.0) : 0.05;
              final isActive = i == active;

              return Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() => _selected = i),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 5),
                    child: Column(
                      children: [
                        Expanded(
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: AnimatedFractionallySizedBox(
                              duration: const Duration(milliseconds: 350),
                              curve: Curves.easeOutCubic,
                              heightFactor: ratio,
                              widthFactor: 1,
                              child: Container(
                                decoration: BoxDecoration(
                                  color: isActive
                                      ? cs.primary
                                      : cs.primary.withValues(alpha: 0.25),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          b.label,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight:
                                isActive ? FontWeight.w800 : FontWeight.w500,
                            color: isActive ? cs.primary : cs.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
        if (maxVal > 0 && active >= 0) ...[
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: cs.primaryContainer.withValues(alpha: 0.6),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.insights_rounded, size: 15, color: cs.primary),
                const SizedBox(width: 6),
                Text(
                  '${bars[active].label}: ${CurrencyFormatter.format(bars[active].amountMinor)}',
                  style: tt.labelLarge?.copyWith(
                    color: cs.onPrimaryContainer,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
