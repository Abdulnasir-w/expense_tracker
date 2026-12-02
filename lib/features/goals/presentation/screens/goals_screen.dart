import 'package:expense_tracker/core/notification/alert.dart';
import 'package:expense_tracker/core/theme/app_pallete.dart';
import 'package:expense_tracker/features/goals/domain/goals.dart';
import 'package:expense_tracker/features/goals/domain/goals_controller.dart';
import 'package:expense_tracker/shared/widgets/color_dots.dart';
import 'package:expense_tracker/shared/widgets/sheet_form.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../shared/widgets/form_kit.dart';
import '../../../../shared/widgets/screen_header.dart';
import '../../../accounts/presentation/controllers/accounts_controller.dart';
import '../../../profile/presentation/widgets/profile_form_widget.dart';

class GoalsScreen extends ConsumerWidget {
  const GoalsScreen({super.key});

  void _openSheet(BuildContext context, {Goal? existing}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => _GoalFormSheet(existing: existing),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final goals = ref.watch(goalsProvider);
    final progress = ref.watch(goalProgressProvider);
    final accounts = ref.watch(activeAccountsProvider);
    final accountMap = {for (final a in accounts) a.id: a};
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final pal = context.palette;

    final totalTarget =
        goals.fold<int>(0, (sum, goal) => sum + goal.targetMinor);
    final totalSaved = goals.fold<int>(
      0,
      (sum, goal) =>
          sum + (progress[goal.id] ?? 0).clamp(0, goal.targetMinor).toInt(),
    );
    final overall = totalTarget > 0 ? totalSaved / totalTarget : 0.0;

    return AppStatusBar(
      child: Scaffold(
        body: Column(
          children: [
            ScreenHeader(
              title: 'Savings goals',
              subtitle: goals.isEmpty
                  ? 'Save towards what matters'
                  : '${goals.length} ${goals.length == 1 ? 'goal' : 'goals'}',
              leading: HeaderAction(
                icon: Icons.arrow_back_rounded,
                tooltip: 'Back',
                onTap: () => Navigator.maybePop(context),
              ),
              actions: [
                HeaderAction(
                  icon: Icons.add_rounded,
                  tooltip: 'New goal',
                  active: true,
                  onTap: () => _openSheet(context),
                ),
              ],
            ),
            Expanded(
              child: goals.isEmpty
                  ? Center(
                      child: SingleChildScrollView(
                        child: EmptyPanel(
                          icon: Icons.flag_rounded,
                          title: 'No savings goals yet',
                          message:
                              'Set a target like an emergency fund or a new phone, then track it here. You will get a notification at 25%, 50%, 75% and when you reach it.',
                          actionLabel: 'Create a goal',
                          onAction: () => _openSheet(context),
                        ),
                      ),
                    )
                  : ListView(
                      padding: const EdgeInsets.only(bottom: 40),
                      children: [
                        Container(
                          margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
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
                                color: pal.heroGradient.last
                                    .withValues(alpha: 0.3),
                                blurRadius: 22,
                                offset: const Offset(0, 10),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('Saved across all goals',
                                  style: tt.labelLarge?.copyWith(
                                      color:
                                          pal.onHero.withValues(alpha: 0.8))),
                              const SizedBox(height: 4),
                              FittedBox(
                                fit: BoxFit.scaleDown,
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  CurrencyFormatter.format(totalSaved),
                                  style: tt.headlineMedium?.copyWith(
                                    color: pal.onHero,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.4,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 14),
                              LinearProgressIndicator(
                                value: overall.clamp(0.0, 1.0),
                                minHeight: 8,
                                borderRadius: BorderRadius.circular(4),
                                color: pal.onHero,
                                backgroundColor:
                                    pal.onHero.withValues(alpha: 0.25),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                '${(overall * 100).floor()}% of ${CurrencyFormatter.format(totalTarget)}',
                                style: tt.bodySmall?.copyWith(
                                    color: pal.onHero.withValues(alpha: 0.8)),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        for (final g in goals)
                          _GoalCard(
                            goal: g,
                            saved: progress[g.id] ?? 0,
                            linkedName: accountMap[g.accountId]?.name,
                            onEdit: () => _openSheet(context, existing: g),
                            onDelete: () async {
                              final ok = await showDialog<bool>(
                                context: context,
                                builder: (c) => AlertDialog(
                                  title: const Text('Delete goal?'),
                                  content: Text(
                                      '"${g.name}" will be removed. Your accounts and transactions are not affected.'),
                                  actions: [
                                    TextButton(
                                        onPressed: () =>
                                            Navigator.pop(c, false),
                                        child: const Text('Cancel')),
                                    FilledButton(
                                        onPressed: () => Navigator.pop(c, true),
                                        child: const Text('Delete')),
                                  ],
                                ),
                              );
                              if (ok == true) {
                                await ref
                                    .read(goalsProvider.notifier)
                                    .delete(g.id);
                              }
                            },
                            onFunds: () => _fundsDialog(context, ref, g),
                          ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                          child: AddRowTile(
                            label: 'New goal',
                            onTap: () => _openSheet(context),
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

  Future<void> _fundsDialog(BuildContext context, WidgetRef ref, Goal g) async {
    final controller = TextEditingController();
    var withdraw = false;
    final result = await showDialog<int>(
      context: context,
      builder: (c) => StatefulBuilder(
        builder: (c, setState) => AlertDialog(
          title: Text(g.name),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              PillToggle(
                selected: withdraw ? 1 : 0,
                onChanged: (i) => setState(() => withdraw = i == 1),
                options: const [
                  PillOption('Add', icon: Icons.add_rounded),
                  PillOption('Withdraw', icon: Icons.remove_rounded),
                ],
              ),
              const SizedBox(height: 14),
              MoneyField(
                controller: controller,
                label: 'Amount',
                currencyCode: CurrencyFormatter.defaultCode,
                textInputAction: TextInputAction.done,
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(c), child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                final minor = parseMinor(controller.text);
                if (minor > 0) Navigator.pop(c, withdraw ? -minor : minor);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    controller.dispose();
    if (result == null) return;
    await ref.read(goalsProvider.notifier).addFunds(g.id, result);
    await ref.read(alertsProvider).checkAll();
  }
}

class _GoalCard extends StatelessWidget {
  const _GoalCard({
    required this.goal,
    required this.saved,
    required this.linkedName,
    required this.onEdit,
    required this.onDelete,
    required this.onFunds,
  });

  final Goal goal;
  final int saved;
  final String? linkedName;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onFunds;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final pal = context.palette;
    final dark = cs.brightness == Brightness.dark;
    final color = Color(goal.colorValue);

    final ratio = goal.targetMinor > 0 ? saved / goal.targetMinor : 0.0;
    final done = ratio >= 1;
    final remaining = (goal.targetMinor - saved).clamp(0, goal.targetMinor);

    String? deadlineText;
    if (goal.deadline != null && !done) {
      final days = DateTime.utc(
              goal.deadline!.year, goal.deadline!.month, goal.deadline!.day)
          .difference(DateTime.utc(
              DateTime.now().year, DateTime.now().month, DateTime.now().day))
          .inDays;
      if (days < 0) {
        deadlineText = 'Deadline passed';
      } else if (days == 0) {
        deadlineText = 'Due today';
      } else if (days < 60) {
        deadlineText = '$days days left';
      } else {
        deadlineText = 'by ${DateFormat('MMM yyyy').format(goal.deadline!)}';
      }
    }

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      decoration: BoxDecoration(
        color: dark ? cs.surfaceContainer : cs.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: done ? pal.income : cs.outlineVariant),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(24),
          onTap: onEdit,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 6, 14),
            child: Column(
              children: [
                Row(
                  children: [
                    SizedBox(
                      width: 62,
                      height: 62,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          CircularProgressIndicator(
                            value: ratio.clamp(0.0, 1.0),
                            strokeWidth: 7,
                            strokeCap: StrokeCap.round,
                            color: done ? pal.income : color,
                            backgroundColor: color.withValues(alpha: 0.15),
                          ),
                          Center(
                            child: done
                                ? Icon(Icons.check_rounded, color: pal.income)
                                : Text(
                                    '${(ratio * 100).floor()}%',
                                    style: tt.labelLarge
                                        ?.copyWith(fontWeight: FontWeight.w800),
                                  ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(goal.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: tt.titleSmall
                                  ?.copyWith(fontWeight: FontWeight.w800)),
                          const SizedBox(height: 2),
                          Text(
                            '${CurrencyFormatter.format(saved)} of ${CurrencyFormatter.format(goal.targetMinor)}',
                            style: tt.bodySmall
                                ?.copyWith(color: cs.onSurfaceVariant),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 4,
                            children: [
                              _Tag(
                                icon: goal.isLinked
                                    ? Icons.link_rounded
                                    : Icons.edit_note_rounded,
                                text: goal.isLinked
                                    ? (linkedName ?? 'Account')
                                    : 'Manual',
                                color: color,
                              ),
                              if (deadlineText != null)
                                _Tag(
                                  icon: Icons.event_rounded,
                                  text: deadlineText,
                                  color: cs.onSurfaceVariant,
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    PopupMenuButton<String>(
                      icon: Icon(Icons.more_vert_rounded,
                          size: 20, color: cs.onSurfaceVariant),
                      onSelected: (v) {
                        if (v == 'edit') onEdit();
                        if (v == 'delete') onDelete();
                      },
                      itemBuilder: (ctx) => const [
                        PopupMenuItem(value: 'edit', child: Text('Edit goal')),
                        PopupMenuItem(value: 'delete', child: Text('Delete')),
                      ],
                    ),
                  ],
                ),
                if (!goal.isLinked) ...[
                  const SizedBox(height: 12),
                  Padding(
                    padding: const EdgeInsets.only(right: 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            done
                                ? 'Goal reached'
                                : '${CurrencyFormatter.format(remaining)} to go',
                            style: tt.labelMedium?.copyWith(
                              color: done ? pal.income : cs.onSurfaceVariant,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        FilledButton.tonalIcon(
                          onPressed: onFunds,
                          icon: const Icon(Icons.add_rounded, size: 18),
                          label: const Text('Add funds'),
                          style: FilledButton.styleFrom(
                              visualDensity: VisualDensity.compact),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.icon, required this.text, required this.color});
  final IconData icon;
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: color),
          const SizedBox(width: 4),
          Text(text,
              style: TextStyle(
                  fontSize: 11, fontWeight: FontWeight.w700, color: color)),
        ],
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Goal form sheet
// ─────────────────────────────────────────────────────────────────────────────

class _GoalFormSheet extends ConsumerStatefulWidget {
  const _GoalFormSheet({this.existing});
  final Goal? existing;

  @override
  ConsumerState<_GoalFormSheet> createState() => _GoalFormSheetState();
}

class _GoalFormSheetState extends ConsumerState<_GoalFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _target;
  late final TextEditingController _saved;
  late bool _linked;
  String? _accountId;
  DateTime? _deadline;
  late Color _color;

  static const _palette = [
    Color(0xFF2F6BEA),
    Color(0xFF0E9F8E),
    Color(0xFF7C6CF0),
    Color(0xFFF59E0B),
    Color(0xFFE11D48),
    Color(0xFF16A34A),
    Color(0xFF546E7A),
  ];

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _name = TextEditingController(text: e?.name ?? '');
    _target = TextEditingController(
        text: e != null ? formatMinorInput(e.targetMinor) : '');
    _saved = TextEditingController(
        text: e != null && !e.isLinked ? formatMinorInput(e.savedMinor) : '');
    _linked = e?.isLinked ?? false;
    _accountId = e?.accountId;
    _deadline = e?.deadline;
    _color = e != null ? Color(e.colorValue) : _palette.first;
  }

  @override
  void dispose() {
    _name.dispose();
    _target.dispose();
    _saved.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_linked && _accountId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Choose the account to track')),
      );
      return;
    }

    final e = widget.existing;
    final goal = Goal(
      id: e?.id ?? const Uuid().v4(),
      name: _name.text.trim(),
      targetMinor: parseMinor(_target.text),
      savedMinor: _linked ? 0 : parseMinor(_saved.text),
      accountId: _linked ? _accountId : null,
      deadline: _deadline,
      colorValue: _color.toARGB32(),
      createdAt: e?.createdAt ?? DateTime.now(),
    );

    if (e != null) {
      await ref.read(goalsProvider.notifier).update(goal);
    } else {
      await ref.read(goalsProvider.notifier).add(goal);
    }
    await ref.read(alertsProvider).checkAll();
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final accounts = ref.watch(activeAccountsProvider);
    final dark = cs.brightness == Brightness.dark;
    final isEdit = widget.existing != null;

    return Form(
      key: _formKey,
      child: SheetForm(
        title: isEdit ? 'Edit goal' : 'New savings goal',
        submitLabel: isEdit ? 'Save changes' : 'Create goal',
        onSubmit: _submit,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextFormField(
              controller: _name,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Goal name',
                hintText: 'e.g. Emergency fund, New phone',
                prefixIcon: Icon(Icons.flag_outlined),
              ),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Enter a name' : null,
            ),
            const SizedBox(height: 14),
            MoneyField(
              controller: _target,
              label: 'Target amount',
              currencyCode: CurrencyFormatter.defaultCode,
              validator: (v) {
                final d = double.tryParse(v?.trim() ?? '');
                if (d == null || d <= 0) return 'Enter a target amount';
                return null;
              },
            ),
            const SizedBox(height: 18),
            const FormLabel('How do you track it?'),
            PillToggle(
              selected: _linked ? 1 : 0,
              onChanged: (i) => setState(() => _linked = i == 1),
              options: const [
                PillOption('Add manually', icon: Icons.edit_note_rounded),
                PillOption('Track account', icon: Icons.link_rounded),
              ],
            ),
            const SizedBox(height: 14),
            if (_linked) ...[
              Text(
                'Progress follows this account\u2019s balance, so every transfer into it counts automatically.',
                style: Theme.of(context)
                    .textTheme
                    .bodySmall
                    ?.copyWith(color: cs.onSurfaceVariant),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final a in accounts)
                    ChoicePill(
                      label: a.name,
                      icon: Icons.account_balance_rounded,
                      color: Color(a.colorValue),
                      selected: _accountId == a.id,
                      onTap: () => setState(() => _accountId = a.id),
                    ),
                ],
              ),
            ] else
              MoneyField(
                controller: _saved,
                label: 'Already saved (optional)',
                currencyCode: CurrencyFormatter.defaultCode,
                textInputAction: TextInputAction.done,
              ),
            const SizedBox(height: 18),
            const FormLabel('Deadline (optional)'),
            Material(
              color: dark ? cs.surfaceContainer : cs.surfaceContainerLowest,
              clipBehavior: Clip.antiAlias,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
                side: BorderSide(color: cs.outlineVariant),
              ),
              child: InkWell(
                onTap: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _deadline ??
                        DateTime.now().add(const Duration(days: 90)),
                    firstDate: DateTime.now(),
                    lastDate:
                        DateTime.now().add(const Duration(days: 365 * 20)),
                  );
                  if (picked != null) setState(() => _deadline = picked);
                },
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  child: Row(
                    children: [
                      Icon(Icons.event_rounded, color: cs.primary),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          _deadline == null
                              ? 'No deadline'
                              : DateFormat('d MMM yyyy').format(_deadline!),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      if (_deadline != null)
                        IconButton(
                          icon: const Icon(Icons.close_rounded),
                          onPressed: () => setState(() => _deadline = null),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),
            const FormLabel('Color'),
            ColorDots(
              colors: _palette,
              selected: _color,
              onSelect: (c) => setState(() => _color = c),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}
