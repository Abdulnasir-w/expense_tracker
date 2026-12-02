import 'package:expense_tracker/core/theme/app_pallete.dart';
import 'package:expense_tracker/core/utils/currency_formatter.dart';
import 'package:expense_tracker/shared/widgets/hero_state_tile.dart';
import 'package:flutter/material.dart';

class HeroCard extends StatelessWidget {
  final int incomeMinor;
  final int expenseMinor;
  final int netMinor;
  final double savingsRate;

  const HeroCard({
    super.key,
    required this.incomeMinor,
    required this.expenseMinor,
    required this.netMinor,
    required this.savingsRate,
  });

  @override
  Widget build(BuildContext context) {
    final pal = context.palette;
    final tt = Theme.of(context).textTheme;
    final surplus = netMinor >= 0;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 14, 16, 0),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: pal.heroGradient,
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(26),
        boxShadow: [
          BoxShadow(
            color: pal.heroGradient.last.withValues(alpha: 0.30),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                'Net cash flow',
                style: tt.labelLarge
                    ?.copyWith(color: pal.onHero.withValues(alpha: 0.8)),
              ),
              const Spacer(),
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
                      surplus
                          ? Icons.trending_up_rounded
                          : Icons.trending_down_rounded,
                      size: 14,
                      color: pal.onHero,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      '${savingsRate.toStringAsFixed(0)}% saved',
                      style: tt.labelMedium?.copyWith(
                        color: pal.onHero,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              '${surplus ? '' : '-'}${CurrencyFormatter.format(netMinor.abs())}',
              style: tt.headlineMedium?.copyWith(
                color: pal.onHero,
                fontWeight: FontWeight.w800,
                letterSpacing: -0.4,
              ),
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: HeroStatTile(
                  label: 'Inflow',
                  value: CurrencyFormatter.formatCompact(incomeMinor),
                  icon: Icons.south_west_rounded,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: HeroStatTile(
                  label: 'Outflow',
                  value: CurrencyFormatter.formatCompact(expenseMinor),
                  icon: Icons.north_east_rounded,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
