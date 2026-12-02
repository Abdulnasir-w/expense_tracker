import 'package:expense_tracker/core/theme/app_category_icons.dart';
import 'package:expense_tracker/core/theme/app_pallete.dart';
import 'package:expense_tracker/core/utils/currency_formatter.dart';
import 'package:expense_tracker/features/dashboard/presentation/widgets/section_header.dart';
import 'package:expense_tracker/features/recurring/domain/entities/recurring_rule_entity.dart';
import 'package:expense_tracker/shared/widgets/category_badge.dart';
import 'package:flutter/material.dart';

int _daysUntilDue(DateTime due) {
  final now = DateTime.now();
  final a = DateTime.utc(now.year, now.month, now.day);
  final b = DateTime.utc(due.year, due.month, due.day);
  return b.difference(a).inDays;
}

String _dueLabel(DateTime due) {
  final d = _daysUntilDue(due);
  if (d < 0) return 'Overdue by ${-d}d';
  if (d == 0) return 'Due today';
  if (d == 1) return 'Due tomorrow';
  return 'Due in $d days';
}

class UpcomingBills extends StatelessWidget {
  const UpcomingBills({super.key, 
    required this.rules,
    required this.categoryMap,
    required this.hidden,
    required this.onManage,
  });

  final List<RecurringRuleEntity> rules;
  final Map<String, dynamic> categoryMap;
  final bool hidden;
  final VoidCallback onManage;

  @override
  Widget build(BuildContext context) {
    final upcoming = rules
        .where((r) => r.isActive && _daysUntilDue(r.nextDueDate) <= 14)
        .toList()
      ..sort((a, b) => a.nextDueDate.compareTo(b.nextDueDate));
    if (upcoming.isEmpty) return const SizedBox.shrink();

    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final pal = context.palette;
    final shown = upcoming.take(3).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeader(
          title: 'Upcoming bills',
          actionLabel: 'Manage',
          onAction: onManage,
        ),
        Card(
          margin: const EdgeInsets.symmetric(horizontal: 16),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (var i = 0; i < shown.length; i++) ...[
                Builder(builder: (context) {
                  final r = shown[i];
                  final cat = categoryMap[r.categoryId];
                  final color = cat != null
                      ? Color(cat.colorValue as int)
                      : Colors.blueGrey;
                  final days = _daysUntilDue(r.nextDueDate);
                  final dueColor = days < 0
                      ? cs.error
                      : (days <= 3 ? pal.warning : cs.onSurfaceVariant);
                  final isExpense = r.type == 'expense';
                  return Padding(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 12),
                    child: Row(
                      children: [
                        CategoryBadge(
                          icon: AppCategoryIcons.getIcon(
                              (cat?.iconKey as String?) ?? 'autorenew'),
                          color: color,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                r.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: tt.bodyMedium
                                    ?.copyWith(fontWeight: FontWeight.w700),
                              ),
                              Text(
                                _dueLabel(r.nextDueDate),
                                style: tt.bodySmall?.copyWith(
                                  color: dueColor,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          hidden
                              ? '••••'
                              : '${isExpense ? '-' : '+'}${CurrencyFormatter.format(r.amountMinor, r.currencyCode)}',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 14,
                            color: isExpense ? pal.expense : pal.income,
                          ),
                        ),
                      ],
                    ),
                  );
                }),
                if (i < shown.length - 1)
                  Divider(height: 1, indent: 72, color: cs.outlineVariant),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
