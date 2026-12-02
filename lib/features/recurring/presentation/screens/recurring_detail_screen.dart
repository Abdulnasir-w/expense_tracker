import 'package:expense_tracker/core/theme/app_pallete.dart';
import 'package:expense_tracker/features/recurring/presentation/widgets/due_bills_sheet.dart';
import 'package:expense_tracker/features/recurring/presentation/widgets/recurring_form_sheet.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_category_icons.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../shared/widgets/category_badge.dart';
import '../../../../shared/widgets/screen_header.dart';
import '../../../accounts/presentation/controllers/accounts_controller.dart';
import '../../../categories/presentation/controllers/categories_controller.dart';
import '../../../transactions/presentation/controllers/transaction_controller.dart';
import '../../domain/entities/recurring_rule_entity.dart';
import '../controllers/recurring_controller.dart';

void openRecurringDetails(BuildContext context, RecurringRuleEntity rule) {
  Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute(builder: (_) => RecurringDetailScreen(rule: rule)),
  );
}

/// Details of one recurring bill: pay it, see history, edit or delete.
class RecurringDetailScreen extends ConsumerStatefulWidget {
  const RecurringDetailScreen({super.key, required this.rule});
  final RecurringRuleEntity rule;

  @override
  ConsumerState<RecurringDetailScreen> createState() =>
      _RecurringDetailScreenState();
}

class _RecurringDetailScreenState extends ConsumerState<RecurringDetailScreen> {
  // Last known version; the provider flickers to "loading" while saving.
  late RecurringRuleEntity _last = widget.rule;

  String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  String _repeatText(RecurringRuleEntity r) {
    const unit = {
      'daily': 'day',
      'weekly': 'week',
      'monthly': 'month',
      'yearly': 'year',
      'quarterly': 'quarter',
      'biweekly': '2 weeks',
    };
    final u = unit[r.frequency.name.toLowerCase()];
    if (u == null) return _cap(r.frequency.name);
    final n = r.interval;
    if (n <= 1) return 'Every $u';
    return 'Every $n ${u}s';
  }

  void _edit() {
    showRecurringForm(
      context,
      categories: ref.read(activeCategoriesProvider),
      accounts: ref.read(activeAccountsProvider),
      existing: _last,
    );
  }

  Future<void> _delete() async {
    final rule = _last;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete this recurring bill?'),
        content: Text(
            '"${rule.title}" will stop repeating. Payments already recorded stay in your transactions.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(c).colorScheme.error,
              foregroundColor: Theme.of(c).colorScheme.onError,
            ),
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    await ref.read(recurringProvider.notifier).deleteRule(rule.id);
    navigator.pop();
    messenger.showSnackBar(SnackBar(content: Text('Deleted "${rule.title}"')));
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final pal = context.palette;
    final dark = cs.brightness == Brightness.dark;

    final all = ref.watch(recurringProvider).value;
    if (all != null) {
      for (final r in all) {
        if (r.id == _last.id) {
          _last = r;
          break;
        }
      }
    }
    final r = _last;

    final cats = ref.watch(categoriesProvider).value ?? [];
    final accs = ref.watch(accountsProvider).value ?? [];
    final cat = cats.where((c) => c.id == r.categoryId).firstOrNull;
    final acc = accs.where((a) => a.id == r.accountId).firstOrNull;

    final isIncome = r.type == 'income';
    final typeColor = isIncome ? pal.income : pal.expense;
    final typeContainer = isIncome ? pal.incomeContainer : pal.expenseContainer;

    // Payments already recorded for this rule
    final history = (ref.watch(transactionControllerProvider).value ?? const [])
        .where((t) => t.recurringRuleId == r.id)
        .toList()
      ..sort((a, b) => b.date.compareTo(a.date));

    return AppStatusBar(
      child: Scaffold(
        body: Column(
          children: [
            ScreenHeader(
              title: 'Recurring bill',
              subtitle: isIncome ? 'Income' : 'Expense',
              leading: HeaderAction(
                icon: Icons.arrow_back_rounded,
                tooltip: 'Back',
                onTap: () => Navigator.maybePop(context),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
                children: [
                  // Hero
                  Container(
                    padding: const EdgeInsets.fromLTRB(20, 22, 20, 22),
                    decoration: BoxDecoration(
                      color: typeContainer.withValues(alpha: dark ? 0.55 : 1),
                      borderRadius: BorderRadius.circular(28),
                    ),
                    child: Column(
                      children: [
                        CategoryBadge(
                          icon: AppCategoryIcons.getIcon(
                              cat?.iconKey ?? 'autorenew'),
                          color:
                              cat != null ? Color(cat.colorValue) : typeColor,
                          size: 56,
                        ),
                        const SizedBox(height: 14),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(
                            '${isIncome ? '+' : '-'}${CurrencyFormatter.format(r.amountMinor, r.currencyCode)}',
                            style: tt.displaySmall?.copyWith(
                              color: typeColor,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.5,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(r.title,
                            textAlign: TextAlign.center,
                            style: tt.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 10),
                        Wrap(
                          spacing: 8,
                          alignment: WrapAlignment.center,
                          children: [
                            _Tag(text: _repeatText(r), color: typeColor),
                            _Tag(
                              text: r.isActive ? 'Active' : 'Paused',
                              color:
                                  r.isActive ? pal.income : cs.onSurfaceVariant,
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  // Pay / status
                  const SizedBox(height: 16),
                  if (r.isActive)
                    DueBillCard(rule: r)
                  else
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: cs.surfaceContainerHigh,
                        borderRadius: BorderRadius.circular(22),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.pause_circle_rounded,
                              color: cs.onSurfaceVariant),
                          const SizedBox(width: 12),
                          const Expanded(
                              child: Text(
                                  'This bill is paused. Resume it to get reminders and confirmations.')),
                          TextButton(
                            onPressed: () => ref
                                .read(recurringProvider.notifier)
                                .toggleRuleActive(r),
                            child: const Text('Resume'),
                          ),
                        ],
                      ),
                    ),

                  // Details
                  const SizedBox(height: 4),
                  Container(
                    decoration: BoxDecoration(
                      color: dark
                          ? cs.surfaceContainer
                          : cs.surfaceContainerLowest,
                      borderRadius: BorderRadius.circular(24),
                      border: Border.all(color: cs.outlineVariant),
                    ),
                    child: Column(
                      children: [
                        _Row(Icons.category_rounded, 'Category',
                            cat?.name ?? 'Category'),
                        _Row(
                            Icons.account_balance_wallet_rounded,
                            isIncome ? 'Into' : 'Paid from',
                            acc?.name ?? 'Account'),
                        _Row(Icons.repeat_rounded, 'Repeats', _repeatText(r)),
                        _Row(
                            Icons.event_rounded,
                            'Next due',
                            DateFormat('EEE, d MMM yyyy')
                                .format(r.nextDueDate)),
                        _Row(Icons.flag_rounded, 'Started',
                            DateFormat('d MMM yyyy').format(r.startDate)),
                        _Row(
                            Icons.event_busy_rounded,
                            'Ends',
                            r.endDate != null
                                ? DateFormat('d MMM yyyy').format(r.endDate!)
                                : 'Never'),
                        _Row(
                          Icons.verified_user_rounded,
                          'Confirmation',
                          r.autoAdd ? 'Adds automatically' : 'Asks you first',
                          last: (r.note ?? '').trim().isEmpty,
                        ),
                        if ((r.note ?? '').trim().isNotEmpty)
                          _Row(Icons.notes_rounded, 'Note', r.note!.trim(),
                              last: true),
                      ],
                    ),
                  ),

                  // Pause switch
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.fromLTRB(18, 6, 10, 6),
                    decoration: BoxDecoration(
                      color: dark
                          ? cs.surfaceContainer
                          : cs.surfaceContainerLowest,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: cs.outlineVariant),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text('Active',
                              style: tt.titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w700)),
                        ),
                        Switch(
                          value: r.isActive,
                          onChanged: (_) => ref
                              .read(recurringProvider.notifier)
                              .toggleRuleActive(r),
                        ),
                      ],
                    ),
                  ),

                  // History
                  if (history.isNotEmpty) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(4, 22, 4, 10),
                      child: Text('Recorded payments',
                          style: tt.titleSmall
                              ?.copyWith(fontWeight: FontWeight.w800)),
                    ),
                    Container(
                      decoration: BoxDecoration(
                        color: dark
                            ? cs.surfaceContainer
                            : cs.surfaceContainerLowest,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: cs.outlineVariant),
                      ),
                      child: Column(
                        children: [
                          for (var i = 0; i < history.length && i < 6; i++)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 18, vertical: 12),
                              decoration: BoxDecoration(
                                border: i ==
                                        (history.length > 6
                                            ? 5
                                            : history.length - 1)
                                    ? null
                                    : Border(
                                        bottom: BorderSide(
                                            color: cs.outlineVariant)),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.check_circle_rounded,
                                      size: 18, color: pal.income),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      DateFormat('d MMM yyyy')
                                          .format(history[i].date),
                                      style: tt.bodyMedium,
                                    ),
                                  ),
                                  Text(
                                    CurrencyFormatter.format(
                                        history[i].amountMinor,
                                        history[i].currencyCode),
                                    style: tt.bodyMedium
                                        ?.copyWith(fontWeight: FontWeight.w800),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),

            // Actions
            Container(
              padding: EdgeInsets.fromLTRB(
                  16, 12, 16, 12 + MediaQuery.paddingOf(context).bottom),
              decoration: BoxDecoration(
                color: cs.surface,
                border: Border(top: BorderSide(color: cs.outlineVariant)),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 54,
                      child: OutlinedButton.icon(
                        onPressed: _delete,
                        icon: const Icon(Icons.delete_outline_rounded),
                        label: const Text('Delete'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: cs.error,
                          side: BorderSide(
                              color: cs.error.withValues(alpha: 0.5)),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14)),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    flex: 2,
                    child: SizedBox(
                      height: 54,
                      child: FilledButton.icon(
                        onPressed: _edit,
                        icon: const Icon(Icons.edit_rounded),
                        label: const Text('Edit bill'),
                      ),
                    ),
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

class _Tag extends StatelessWidget {
  const _Tag({required this.text, required this.color});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.14),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(text,
            style: TextStyle(
                color: color, fontWeight: FontWeight.w800, fontSize: 12)),
      );
}

class _Row extends StatelessWidget {
  const _Row(this.icon, this.label, this.value, {this.last = false});
  final IconData icon;
  final String label;
  final String value;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
      decoration: BoxDecoration(
        border:
            last ? null : Border(bottom: BorderSide(color: cs.outlineVariant)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 20, color: cs.primary),
          const SizedBox(width: 14),
          SizedBox(
            width: 100,
            child: Text(label,
                style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant)),
          ),
          Expanded(
            child: Text(value,
                textAlign: TextAlign.end,
                style: tt.bodyMedium?.copyWith(fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }
}
