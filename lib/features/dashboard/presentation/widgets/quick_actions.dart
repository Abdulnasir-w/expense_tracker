import 'package:expense_tracker/core/router/app_routes.dart';
import 'package:expense_tracker/core/theme/app_pallete.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class QuickActions extends StatelessWidget {
  const QuickActions({super.key});

  @override
  Widget build(BuildContext context) {
    final pal = context.palette;
    final cs = Theme.of(context).colorScheme;

    final items = <_QA>[
      _QA('Income', Icons.south_west_rounded, pal.income, pal.incomeContainer,
          () => context.push(AppRoutes.addIncome)),
      _QA('Expense', Icons.north_east_rounded, pal.expense,
          pal.expenseContainer, () => context.push(AppRoutes.addExpense)),
      _QA('Transfer', Icons.swap_horiz_rounded, cs.primary, cs.primaryContainer,
          () => context.push(AppRoutes.addTransfer)),
      _QA('Reports', Icons.pie_chart_rounded, cs.secondary,
          cs.secondaryContainer, () => context.go(AppRoutes.statistics)),
    ];

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
      child: Row(
        children: [
          for (var i = 0; i < items.length; i++) ...[
            if (i > 0) const SizedBox(width: 12),
            Expanded(
              child: Column(
                children: [
                  Material(
                    color: items[i].bg,
                    borderRadius: BorderRadius.circular(20),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: items[i].onTap,
                      child: SizedBox(
                        height: 60,
                        width: double.infinity,
                        child:
                            Icon(items[i].icon, color: items[i].fg, size: 26),
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    items[i].label,
                    style: Theme.of(context)
                        .textTheme
                        .labelMedium
                        ?.copyWith(fontWeight: FontWeight.w600),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _QA {
  const _QA(this.label, this.icon, this.fg, this.bg, this.onTap);
  final String label;
  final IconData icon;
  final Color fg;
  final Color bg;
  final VoidCallback onTap;
}
