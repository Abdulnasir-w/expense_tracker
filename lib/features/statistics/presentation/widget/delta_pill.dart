import 'package:expense_tracker/core/theme/app_pallete.dart';
import 'package:flutter/material.dart';

class DeltaPill extends StatelessWidget {
  final int pct;
  final bool goodWhenUp;
  final String caption;
  const DeltaPill({
    super.key,
    required this.pct,
    required this.goodWhenUp,
    required this.caption,
  });

  @override
  Widget build(BuildContext context) {
    final pal = context.palette;
    final up = pct > 0;
    final good = up == goodWhenUp;
    final color = good ? pal.income : pal.expense;
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.14),
            borderRadius: BorderRadius.circular(20),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                up ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
                size: 13,
                color: color,
              ),
              const SizedBox(width: 2),
              Text(
                '${pct.abs()}%',
                style: tt.labelMedium
                    ?.copyWith(color: color, fontWeight: FontWeight.w800),
              ),
            ],
          ),
        ),
        const SizedBox(height: 2),
        Text(caption,
            style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
      ],
    );
  }
}
