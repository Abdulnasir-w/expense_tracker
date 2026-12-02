import 'package:expense_tracker/core/theme/app_pallete.dart';
import 'package:expense_tracker/shared/widgets/category_badge.dart';
import 'package:flutter/material.dart';

class AccountCard extends StatelessWidget {
  const AccountCard({
    super.key,
    required this.name,
    required this.icon,
    required this.accent,
    required this.balanceText,
    required this.negative,
  });

  final String name;
  final IconData icon;
  final Color accent;
  final String balanceText;
  final bool negative;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final pal = context.palette;
    final dark = cs.brightness == Brightness.dark;
    final base = dark ? cs.surfaceContainer : cs.surfaceContainerLowest;

    return Container(
      width: 176,
      margin: const EdgeInsets.only(right: 12, top: 2, bottom: 6),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: base,
        gradient: LinearGradient(
          colors: [
            accent.withValues(alpha: 0.18),
            accent.withValues(alpha: 0.02)
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: accent.withValues(alpha: 0.30)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CategoryBadge(icon: icon, color: accent, size: 36),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
            ],
          ),
          const Spacer(),
          Text('Balance',
              style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant)),
          const SizedBox(height: 2),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              balanceText,
              style: tt.titleMedium?.copyWith(
                fontWeight: FontWeight.w800,
                color: negative ? pal.expense : cs.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
