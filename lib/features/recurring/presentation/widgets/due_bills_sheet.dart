import 'package:expense_tracker/core/notification/alert.dart';
import 'package:expense_tracker/core/theme/app_pallete.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_category_icons.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../shared/widgets/category_badge.dart';
import '../../../accounts/presentation/controllers/accounts_controller.dart';
import '../../../categories/presentation/controllers/categories_controller.dart';
import '../../../profile/presentation/widgets/profile_form_widget.dart';
import '../../domain/entities/recurring_rule_entity.dart';
import '../controllers/recurring_controller.dart';

/// Opens the "Did you pay this?" sheet.
///  - no [ruleIds]: the bills that are due and not snoozed (automatic prompt)
///  - [ruleIds]: exactly those bills, even if snoozed or not due yet
Future<void> showDueBillsSheet(BuildContext context, {List<String>? ruleIds}) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true, // above the floating nav bar
    builder: (_) => _DueBillsSheet(ruleIds: ruleIds),
  );
}

int _daysUntil(DateTime due) {
  final now = DateTime.now();
  final a = DateTime.utc(now.year, now.month, now.day);
  final b = DateTime.utc(due.year, due.month, due.day);
  return b.difference(a).inDays; // negative = overdue
}

String _dueText(DateTime due) {
  final d = _daysUntil(due);
  if (d < 0) {
    return 'Overdue by ${-d} ${-d == 1 ? 'day' : 'days'} (${DateFormat('d MMM').format(due)})';
  }
  if (d == 0) return 'Due today';
  if (d == 1) return 'Due tomorrow';
  return 'Due in $d days';
}

/// Card shown on Home and on the Recurring screen when bills need an answer.
class DueBillsBanner extends ConsumerWidget {
  const DueBillsBanner({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final due = ref.watch(dueBillsProvider);
    if (due.isEmpty) return const SizedBox.shrink();

    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final pal = context.palette;
    final names = due.take(2).map((d) => d.rule.title).join(', ');

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      padding: const EdgeInsets.fromLTRB(16, 14, 12, 14),
      decoration: BoxDecoration(
        color: pal.warning.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: pal.warning.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: pal.warning.withValues(alpha: 0.2),
              shape: BoxShape.circle,
            ),
            child: Icon(Icons.event_available_rounded, color: pal.warning),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  due.length == 1
                      ? '1 bill needs your answer'
                      : '${due.length} bills need your answer',
                  style: tt.titleSmall?.copyWith(fontWeight: FontWeight.w800),
                ),
                Text(
                  due.length > 2 ? '$names and more' : names,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tt.bodySmall?.copyWith(color: cs.onSurfaceVariant),
                ),
              ],
            ),
          ),
          FilledButton(
            onPressed: () => showDueBillsSheet(context),
            style: FilledButton.styleFrom(
                visualDensity: VisualDensity.compact,
                backgroundColor: pal.warning,
                foregroundColor: Colors.black87),
            child: const Text('Review'),
          ),
        ],
      ),
    );
  }
}

class _DueBillsSheet extends ConsumerStatefulWidget {
  const _DueBillsSheet({this.ruleIds});
  final List<String>? ruleIds;

  @override
  ConsumerState<_DueBillsSheet> createState() => _DueBillsSheetState();
}

class _DueBillsSheetState extends ConsumerState<_DueBillsSheet> {
  late final List<RecurringRuleEntity> _items;
  final Set<String> _answered = {};

  @override
  void initState() {
    super.initState();
    final ids = widget.ruleIds;
    if (ids == null) {
      _items = ref.read(dueBillsProvider).map((d) => d.rule).toList();
    } else {
      final rules = ref.read(recurringProvider).value ?? const [];
      _items = rules.where((r) => ids.contains(r.id)).toList();
    }
  }

  @override
  Widget build(BuildContext context) {
    final tt = Theme.of(context).textTheme;
    final cs = Theme.of(context).colorScheme;
    final items = _items.where((r) => !_answered.contains(r.id)).toList();

    // Close once every card has been answered.
    if (items.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && Navigator.of(context).canPop()) {
          Navigator.of(context).pop();
        }
      });
      return const SizedBox(height: 80);
    }

    final single = widget.ruleIds != null;

    return SafeArea(
      child: ConstrainedBox(
        constraints:
            BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
              child: Text(single ? 'Confirm payment' : 'Did you pay these?',
                  style: tt.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
              child: Text(
                'Nothing is recorded until you confirm.',
                style: tt.bodyMedium?.copyWith(color: cs.onSurfaceVariant),
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                children: [
                  for (final r in items)
                    DueBillCard(
                      key: ValueKey(r.id),
                      rule: r,
                      onAnswered: () => setState(() => _answered.add(r.id)),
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

/// One bill with its answers. Works for bills that are due, overdue or still
/// upcoming (those can be paid early).
class DueBillCard extends ConsumerStatefulWidget {
  const DueBillCard({super.key, required this.rule, this.onAnswered});
  final RecurringRuleEntity rule;
  final VoidCallback? onAnswered;

  @override
  ConsumerState<DueBillCard> createState() => _DueBillCardState();
}

class _DueBillCardState extends ConsumerState<DueBillCard> {
  int? _amountOverride;
  bool _busy = false;

  void _answered() {
    widget.onAnswered?.call();
    if (mounted) {
      setState(() {
        _busy = false;
        _amountOverride = null;
      });
    }
  }

  Future<void> _editAmount() async {
    final rule = widget.rule;
    final controller = TextEditingController(
        text: formatMinorInput(_amountOverride ?? rule.amountMinor));
    final result = await showDialog<int>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Actual amount'),
        content: MoneyField(
          controller: controller,
          label: 'Amount',
          currencyCode: rule.currencyCode,
          textInputAction: TextInputAction.done,
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              final v = parseMinor(controller.text);
              if (v > 0) Navigator.pop(c, v);
            },
            child: const Text('Use this'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (result != null && mounted) setState(() => _amountOverride = result);
  }

  Future<void> _paid() async {
    setState(() => _busy = true);
    final rule = widget.rule;
    final isIncome = rule.type == 'income';
    final messenger = ScaffoldMessenger.of(context);
    await ref
        .read(recurringProvider.notifier)
        .confirmPaid(rule, amountMinor: _amountOverride);
    await ref.read(alertsProvider).checkAll();
    messenger.showSnackBar(SnackBar(
      content: Text(isIncome
          ? '${rule.title} recorded as received'
          : '${rule.title} recorded as paid'),
    ));
    _answered();
  }

  void _notYet() {
    final messenger = ScaffoldMessenger.of(context);
    ref.read(recurringProvider.notifier).snooze(widget.rule);
    messenger.showSnackBar(const SnackBar(
      content: Text(
          'No problem. It stays under Upcoming bills so you can pay it any time.'),
    ));
    _answered();
  }

  Future<void> _skip() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Skip this one?'),
        content: const Text(
            'No transaction will be recorded for this date. The next due date moves forward.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Skip')),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _busy = true);
    await ref.read(recurringProvider.notifier).skip(widget.rule);
    _answered();
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final pal = context.palette;
    final dark = cs.brightness == Brightness.dark;
    final rule = widget.rule;
    final isIncome = rule.type == 'income';

    final cats = ref.watch(activeCategoriesProvider);
    final accs = ref.watch(activeAccountsProvider);
    final cat = cats.where((c) => c.id == rule.categoryId).firstOrNull;
    final acc = accs.where((a) => a.id == rule.accountId).firstOrNull;

    final days = _daysUntil(rule.nextDueDate);
    final isDue = days <= 0;
    final overdue = days < 0;
    final amount = _amountOverride ?? rule.amountMinor;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: dark ? cs.surfaceContainer : cs.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
            color:
                overdue ? cs.error.withValues(alpha: 0.5) : cs.outlineVariant),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CategoryBadge(
                icon: AppCategoryIcons.getIcon(cat?.iconKey ?? 'autorenew'),
                color: cat != null ? Color(cat.colorValue) : cs.primary,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(rule.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: tt.titleSmall
                            ?.copyWith(fontWeight: FontWeight.w800)),
                    Text(
                      _dueText(rule.nextDueDate),
                      style: tt.bodySmall?.copyWith(
                        color: overdue
                            ? cs.error
                            : (isDue ? pal.warning : cs.onSurfaceVariant),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (acc != null)
                      Text(
                        isIncome ? 'Into ${acc.name}' : 'From ${acc.name}',
                        style:
                            tt.labelSmall?.copyWith(color: cs.onSurfaceVariant),
                      ),
                  ],
                ),
              ),
              InkWell(
                onTap: _busy ? null : _editAmount,
                borderRadius: BorderRadius.circular(10),
                child: Padding(
                  padding: const EdgeInsets.all(4),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        CurrencyFormatter.format(amount, rule.currencyCode),
                        style: tt.titleSmall?.copyWith(
                          fontWeight: FontWeight.w800,
                          color: isIncome ? pal.income : pal.expense,
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.edit_rounded, size: 11, color: cs.primary),
                          const SizedBox(width: 3),
                          Text(
                            _amountOverride != null ? 'changed' : 'edit amount',
                            style: TextStyle(
                                fontSize: 10,
                                color: cs.primary,
                                fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                flex: 3,
                child: FilledButton.icon(
                  onPressed: _busy ? null : _paid,
                  icon: const Icon(Icons.check_rounded, size: 18),
                  label: Text(isDue
                      ? (isIncome ? 'Received' : 'Yes, paid')
                      : (isIncome ? 'Received early' : 'Pay now')),
                ),
              ),
              if (isDue) ...[
                const SizedBox(width: 8),
                Expanded(
                  flex: 2,
                  child: OutlinedButton(
                    onPressed: _busy ? null : _notYet,
                    child: const Text('Not yet'),
                  ),
                ),
              ],
              const SizedBox(width: 4),
              TextButton(
                onPressed: _busy ? null : _skip,
                child: const Text('Skip'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
