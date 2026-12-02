import 'package:flutter/material.dart';

class EmptyCard extends StatelessWidget {
  const EmptyCard({
    super.key,
    required this.filtered,
    required this.monthLabel,
    required this.isCurrentMonth,
    required this.hasPrevious,
    required this.onAdd,
    required this.onClear,
  });

  final bool filtered;
  final String monthLabel;
  final bool isCurrentMonth;
  final bool hasPrevious;
  final VoidCallback onAdd;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;

    final title = filtered
        ? 'No matching transactions'
        : (isCurrentMonth
            ? 'Nothing logged in $monthLabel yet'
            : 'No transactions in $monthLabel');
    final message = filtered
        ? 'Try a different search or clear your filters.'
        : (hasPrevious && isCurrentMonth
            ? 'Add one now, or look at your previous months below.'
            : 'Add your first expense or income to start tracking.');

    return Padding(
      padding: const EdgeInsets.fromLTRB(32, 28, 32, 8),
      child: Column(
        children: [
          Container(
            width: 84,
            height: 84,
            decoration: BoxDecoration(
              color: cs.primaryContainer.withValues(alpha: 0.6),
              shape: BoxShape.circle,
            ),
            child: Icon(
              filtered ? Icons.search_off_rounded : Icons.receipt_long_rounded,
              size: 38,
              color: cs.primary,
            ),
          ),
          const SizedBox(height: 16),
          Text(title,
              textAlign: TextAlign.center,
              style: tt.titleMedium?.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 6),
          Text(message,
              textAlign: TextAlign.center,
              style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
          const SizedBox(height: 16),
          if (filtered)
            FilledButton.tonal(
                onPressed: onClear, child: const Text('Clear filters'))
          else if (isCurrentMonth)
            FilledButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Add transaction'),
            ),
        ],
      ),
    );
  }
}
