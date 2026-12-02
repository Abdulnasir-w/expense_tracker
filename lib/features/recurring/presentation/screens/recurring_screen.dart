import 'package:expense_tracker/core/theme/app_pallete.dart';
import 'package:expense_tracker/shared/widgets/hero_state_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_category_icons.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../shared/widgets/category_badge.dart';
import '../../../../shared/widgets/form_kit.dart';
import '../../../../shared/widgets/screen_header.dart';
import '../../../accounts/presentation/controllers/accounts_controller.dart';
import '../../../categories/presentation/controllers/categories_controller.dart';
import '../../domain/entities/recurring_rule_entity.dart';
import '../controllers/recurring_controller.dart';
import '../widgets/due_bills_sheet.dart';
import '../widgets/recurring_form_sheet.dart';
import 'recurring_detail_screen.dart';

String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// Approximate number of times a rule fires per month, from the enum name.
double _perMonth(String frequencyName) {
  switch (frequencyName.toLowerCase()) {
    case 'daily':
      return 30.4;
    case 'weekly':
      return 4.35;
    case 'biweekly':
      return 2.17;
    case 'monthly':
      return 1;
    case 'quarterly':
      return 1 / 3;
    case 'yearly':
    case 'annually':
      return 1 / 12;
    default:
      return 1;
  }
}

int _daysUntil(DateTime due) {
  final now = DateTime.now();
  final a = DateTime.utc(now.year, now.month, now.day);
  final b = DateTime.utc(due.year, due.month, due.day);
  return b.difference(a).inDays;
}

String _dueText(DateTime due) {
  final d = _daysUntil(due);
  if (d < 0) return 'Overdue by ${-d}d';
  if (d == 0) return 'Due today';
  if (d == 1) return 'Due tomorrow';
  if (d < 8) return 'Due in $d days';
  return 'Due ${DateFormat('MMM d').format(due)}';
}

class RecurringScreen extends ConsumerWidget {
  const RecurringScreen({super.key});

  Future<void> _confirmDelete(
      BuildContext context, WidgetRef ref, RecurringRuleEntity rule) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete this recurring bill?'),
        content: Text(
            '"${rule.title}" will stop repeating. Payments already recorded stay in your transactions.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
        ],
      ),
    );
    if (ok == true) {
      await ref.read(recurringProvider.notifier).deleteRule(rule.id);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final rulesAsync = ref.watch(recurringProvider);
    final categories = ref.watch(activeCategoriesProvider);
    final categoryMap = {for (var c in categories) c.id: c};
    final accounts = ref.watch(activeAccountsProvider);
    final accountMap = {for (var a in accounts) a.id: a};
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final pal = context.palette;

    void openForm({RecurringRuleEntity? existing}) => showRecurringForm(
          context,
          categories: categories,
          accounts: accounts,
          existing: existing,
        );

    return AppStatusBar(
      child: Scaffold(
        body: Column(
          children: [
            ScreenHeader(
              title: 'Recurring',
              subtitle: 'Bills, subscriptions and salary',
              leading: HeaderAction(
                icon: Icons.arrow_back_rounded,
                tooltip: 'Back',
                onTap: () => Navigator.maybePop(context),
              ),
              actions: [
                HeaderAction(
                  icon: Icons.sync_rounded,
                  tooltip: 'Add automatic items now',
                  onTap: () async {
                    final count = await ref
                        .read(recurringProvider.notifier)
                        .processDueRules();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(count > 0
                              ? 'Added $count automatic transactions'
                              : 'Nothing to add automatically'),
                        ),
                      );
                    }
                  },
                ),
                const SizedBox(width: 10),
                HeaderAction(
                  icon: Icons.add_rounded,
                  tooltip: 'Add recurring rule',
                  active: true,
                  onTap: () => openForm(),
                ),
              ],
            ),
            Expanded(
              child: rulesAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (err, _) => Center(child: Text('Error: $err')),
                data: (rules) {
                  if (rules.isEmpty) {
                    return Center(
                      child: SingleChildScrollView(
                        child: EmptyPanel(
                          icon: Icons.autorenew_rounded,
                          title: 'No recurring items yet',
                          message:
                              'Add rent, subscriptions or a monthly salary. We remind you and ask before anything is recorded.',
                          actionLabel: 'Add recurring rule',
                          onAction: () => openForm(),
                        ),
                      ),
                    );
                  }

                  final active = rules.where((r) => r.isActive).toList()
                    ..sort((a, b) => a.nextDueDate.compareTo(b.nextDueDate));
                  final paused = rules.where((r) => !r.isActive).toList();

                  var outflow = 0.0;
                  var inflow = 0.0;
                  var dueSoon = 0;
                  for (final r in active) {
                    final monthly = r.amountMinor * _perMonth(r.frequency.name);
                    if (r.type == 'expense') {
                      outflow += monthly;
                    } else {
                      inflow += monthly;
                    }
                    if (_daysUntil(r.nextDueDate) <= 7) dueSoon++;
                  }

                  Widget tile(RecurringRuleEntity rule) => _RecurringTile(
                        rule: rule,
                        category: categoryMap[rule.categoryId],
                        accountName:
                            accountMap[rule.accountId]?.name ?? 'Account',
                        onOpen: () => openRecurringDetails(context, rule),
                        onToggle: () => ref
                            .read(recurringProvider.notifier)
                            .toggleRuleActive(rule),
                        onEdit: () => openForm(existing: rule),
                        onDelete: () => _confirmDelete(context, ref, rule),
                      );

                  return ListView(
                    padding: const EdgeInsets.only(bottom: 40),
                    children: [
                      // Bills waiting for an answer
                      const DueBillsBanner(),

                      // ── Summary hero ──────────────────────────────
                      Container(
                        margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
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
                              color: pal.heroGradient.last.withValues(alpha: 0.3),
                              blurRadius: 22,
                              offset: const Offset(0, 10),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Bills and subscriptions per month',
                              style: tt.labelLarge?.copyWith(
                                  color: pal.onHero.withValues(alpha: 0.8)),
                            ),
                            const SizedBox(height: 4),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                CurrencyFormatter.format(outflow.round()),
                                style: tt.headlineMedium?.copyWith(
                                  color: pal.onHero,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.4,
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                Expanded(
                                  child: HeroStatTile(
                                    label: 'Income / month',
                                    value: CurrencyFormatter.formatCompact(
                                        inflow.round()),
                                    icon: Icons.south_west_rounded,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: HeroStatTile(
                                    label: 'Due this week',
                                    value: '$dueSoon',
                                    icon: Icons.event_rounded,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      if (active.isNotEmpty) ...[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 22, 20, 10),
                          child: Text(
                            'Upcoming · ${active.length}',
                            style: tt.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                        ),
                        for (final r in active) tile(r),
                      ],

                      if (paused.isNotEmpty) ...[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(20, 22, 20, 10),
                          child: Text(
                            'Paused · ${paused.length}',
                            style: tt.titleSmall?.copyWith(
                              color: cs.onSurfaceVariant,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        for (final r in paused)
                          Opacity(opacity: 0.6, child: tile(r)),
                      ],

                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                        child: AddRowTile(
                          label: 'Add recurring rule',
                          onTap: () => openForm(),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RecurringTile extends StatelessWidget {
  const _RecurringTile({
    required this.rule,
    required this.category,
    required this.accountName,
    required this.onOpen,
    required this.onToggle,
    required this.onEdit,
    required this.onDelete,
  });

  final RecurringRuleEntity rule;
  final dynamic category;
  final String accountName;
  final VoidCallback onOpen;
  final VoidCallback onToggle;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final pal = context.palette;
    final dark = cs.brightness == Brightness.dark;

    final catColor =
        category != null ? Color(category.colorValue as int) : Colors.blueGrey;
    final isExpense = rule.type == 'expense';
    final days = _daysUntil(rule.nextDueDate);
    final isDue = rule.isActive && !rule.autoAdd && days <= 0;
    final dueColor = !rule.isActive
        ? cs.onSurfaceVariant
        : (days < 0
            ? cs.error
            : (days <= 3 ? pal.warning : cs.onSurfaceVariant));

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      decoration: BoxDecoration(
        color: dark ? cs.surfaceContainer : cs.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
            color: isDue ? pal.warning.withValues(alpha: 0.6) : cs.outlineVariant),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onOpen,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 4, 14),
            child: Row(
              children: [
                CategoryBadge(
                  icon: AppCategoryIcons.getIcon(
                      (category?.iconKey as String?) ?? 'autorenew'),
                  color: catColor,
                  size: 46,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        rule.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 7, vertical: 2),
                            decoration: BoxDecoration(
                              color: cs.primaryContainer.withValues(alpha: 0.6),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              _cap(rule.frequency.name),
                              style: tt.labelSmall?.copyWith(
                                color: cs.onPrimaryContainer,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Text(
                            !rule.isActive
                                ? 'Paused'
                                : (isDue
                                    ? '${_dueText(rule.nextDueDate)} · tap to pay'
                                    : _dueText(rule.nextDueDate)),
                            style: tt.labelSmall?.copyWith(
                              color: dueColor,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        accountName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tt.labelSmall?.copyWith(color: cs.onSurfaceVariant),
                      ),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${isExpense ? '-' : '+'}${CurrencyFormatter.format(rule.amountMinor, rule.currencyCode)}',
                      style: tt.titleSmall?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: isExpense ? pal.expense : pal.income,
                      ),
                    ),
                    Switch(
                      value: rule.isActive,
                      onChanged: (_) => onToggle(),
                      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ],
                ),
                PopupMenuButton<String>(
                  icon: Icon(Icons.more_vert_rounded,
                      size: 20, color: cs.onSurfaceVariant),
                  onSelected: (val) {
                    if (val == 'open') onOpen();
                    if (val == 'edit') onEdit();
                    if (val == 'delete') onDelete();
                  },
                  itemBuilder: (ctx) => const [
                    PopupMenuItem(value: 'open', child: Text('View details')),
                    PopupMenuItem(value: 'edit', child: Text('Edit rule')),
                    PopupMenuItem(value: 'delete', child: Text('Delete')),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}