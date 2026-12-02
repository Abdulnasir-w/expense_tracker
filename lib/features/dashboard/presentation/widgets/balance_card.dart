import 'package:expense_tracker/core/theme/app_pallete.dart';
import 'package:expense_tracker/core/utils/currency_formatter.dart';
import 'package:expense_tracker/shared/widgets/hero_state_tile.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

class BalanceCard extends StatelessWidget {
  const BalanceCard({
    super.key,
    required this.balanceMinor,
    required this.monthIncome,
    required this.monthExpense,
    required this.hidden,
    required this.onToggle,
  });

  final int balanceMinor;
  final int monthIncome;
  final int monthExpense;
  final bool hidden;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final pal = context.palette;
    final tt = Theme.of(context).textTheme;
    final net = monthIncome - monthExpense;
    final month = DateFormat('MMM').format(DateTime.now());
    String compact(int v) =>
        hidden ? '••••' : CurrencyFormatter.formatCompact(v);

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 18, 16, 0),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: pal.heroGradient,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(28),
        boxShadow: [
          BoxShadow(
            color: pal.heroGradient.last.withValues(alpha: 0.35),
            blurRadius: 24,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(28),
        child: Stack(
          children: [
            Positioned(
              right: -40,
              top: -40,
              child: _Orb(size: 170, color: pal.onHero.withValues(alpha: 0.08)),
            ),
            Positioned(
              left: -30,
              bottom: -60,
              child: _Orb(size: 150, color: pal.onHero.withValues(alpha: 0.06)),
            ),
            Padding(
              padding: const EdgeInsets.all(22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'Total balance',
                        style: tt.labelLarge?.copyWith(
                          color: pal.onHero.withValues(alpha: 0.8),
                        ),
                      ),
                      const Spacer(),
                      Semantics(
                        button: true,
                        label: hidden ? 'Show balance' : 'Hide balance',
                        child: InkWell(
                          onTap: onToggle,
                          customBorder: const CircleBorder(),
                          child: Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: pal.onHero.withValues(alpha: 0.14),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              hidden
                                  ? Icons.visibility_off_rounded
                                  : Icons.visibility_rounded,
                              size: 18,
                              color: pal.onHero,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  AnimatedSwitcher(
                    duration: const Duration(milliseconds: 200),
                    child: FittedBox(
                      key: ValueKey(hidden),
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        hidden
                            ? '••••••'
                            : CurrencyFormatter.format(balanceMinor),
                        style: tt.displaySmall?.copyWith(
                          color: pal.onHero,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: pal.onHero.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          net >= 0
                              ? Icons.trending_up_rounded
                              : Icons.trending_down_rounded,
                          size: 15,
                          color: pal.onHero,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          hidden
                              ? 'This month'
                              : '${net >= 0 ? '+' : '-'}${CurrencyFormatter.formatCompact(net.abs())} this month',
                          style: tt.labelMedium?.copyWith(
                            color: pal.onHero,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 20),
                  Row(
                    children: [
                      Expanded(
                        child: HeroStatTile(
                          label: 'Income · $month',
                          value: compact(monthIncome),
                          icon: Icons.south_west_rounded,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: HeroStatTile(
                          label: 'Spent · $month',
                          value: compact(monthExpense),
                          icon: Icons.north_east_rounded,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Orb extends StatelessWidget {
  const _Orb({required this.size, required this.color});
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      );
}
