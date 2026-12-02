import 'package:expense_tracker/features/statistics/presentation/screens/statistics_screen.dart';
import 'package:flutter/material.dart';

class TimeRangeSelector extends StatelessWidget {
  final AnalyticsTimeRange selected;
  final ValueChanged<AnalyticsTimeRange> onChanged;

  const TimeRangeSelector(
      {super.key, required this.selected, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dark = cs.brightness == Brightness.dark;
    const ranges = [
      (AnalyticsTimeRange.week, 'Week'),
      (AnalyticsTimeRange.month, 'Month'),
      (AnalyticsTimeRange.year, 'Year'),
      (AnalyticsTimeRange.all, 'All'),
    ];
    final index = ranges.indexWhere((r) => r.$1 == selected);

    return Container(
      height: 46,
      margin: const EdgeInsets.fromLTRB(16, 6, 16, 0),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: dark ? cs.surfaceContainerLow : cs.surfaceContainer,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Stack(
        children: [
          AnimatedAlign(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment(-1 + (2 * index / (ranges.length - 1)), 0),
            child: FractionallySizedBox(
              widthFactor: 1 / ranges.length,
              heightFactor: 1,
              child: Container(
                decoration: BoxDecoration(
                  color: dark
                      ? cs.surfaceContainerHighest
                      : cs.surfaceContainerLowest,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: dark ? 0.25 : 0.08),
                      blurRadius: 6,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Row(
            children: [
              for (final r in ranges)
                Expanded(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => onChanged(r.$1),
                    child: Center(
                      child: AnimatedDefaultTextStyle(
                        duration: const Duration(milliseconds: 200),
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: r.$1 == selected
                              ? FontWeight.w800
                              : FontWeight.w500,
                          color: r.$1 == selected
                              ? cs.primary
                              : cs.onSurfaceVariant,
                        ),
                        child: Text(r.$2),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
