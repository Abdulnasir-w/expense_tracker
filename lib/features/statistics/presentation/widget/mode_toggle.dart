import 'package:expense_tracker/core/theme/app_pallete.dart';
import 'package:flutter/material.dart';

class ModeToggle extends StatelessWidget {
  final bool isExpense;
  final int expenseCount;
  final int incomeCount;
  final ValueChanged<bool> onChanged;

  const ModeToggle({
    super.key,
    required this.isExpense,
    required this.expenseCount,
    required this.incomeCount,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final pal = context.palette;
    final dark = cs.brightness == Brightness.dark;

    Widget pill({
      required bool active,
      required String label,
      required IconData icon,
      required Color fg,
      required Color bg,
      required VoidCallback onTap,
    }) {
      return Expanded(
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            padding: const EdgeInsets.symmetric(vertical: 11),
            decoration: BoxDecoration(
              color: active ? bg : Colors.transparent,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 16, color: active ? fg : cs.onSurfaceVariant),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: active ? FontWeight.w800 : FontWeight.w500,
                    color: active ? fg : cs.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: dark ? cs.surfaceContainerLow : cs.surfaceContainer,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          pill(
            active: isExpense,
            label: 'Expenses ($expenseCount)',
            icon: Icons.north_east_rounded,
            fg: pal.expense,
            bg: pal.expenseContainer,
            onTap: () => onChanged(true),
          ),
          pill(
            active: !isExpense,
            label: 'Income ($incomeCount)',
            icon: Icons.south_west_rounded,
            fg: pal.income,
            bg: pal.incomeContainer,
            onTap: () => onChanged(false),
          ),
        ],
      ),
    );
  }
}
