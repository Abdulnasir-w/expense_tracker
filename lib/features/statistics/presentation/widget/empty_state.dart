import 'package:flutter/material.dart';

class EmptyState extends StatelessWidget {
  final bool isExpense;
  const EmptyState({super.key, required this.isExpense});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 32),
      child: Column(
        children: [
          Container(
            width: 88,
            height: 88,
            decoration: BoxDecoration(
              color: cs.primaryContainer.withValues(alpha: 0.6),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.insights_rounded, size: 40, color: cs.primary),
          ),
          const SizedBox(height: 18),
          Text(
            isExpense
                ? 'No expenses in this period'
                : 'No income in this period',
            style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w800),
          ),
          const SizedBox(height: 6),
          Text(
            'Try another time range above, or log a new transaction.',
            textAlign: TextAlign.center,
            style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
