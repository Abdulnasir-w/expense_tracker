import 'package:expense_tracker/core/theme/app_pallete.dart';
import 'package:expense_tracker/shared/widgets/sheet_form.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/theme/app_category_icons.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../shared/widgets/category_badge.dart';
import '../../../../shared/widgets/form_kit.dart';
import '../../../../shared/widgets/screen_header.dart';
import '../../../categories/domain/entities/category_entity.dart';
import '../../../categories/presentation/controllers/categories_controller.dart';
import '../../domain/entities/budget_entity.dart';
import '../controllers/budgets_controller.dart';

class BudgetsScreen extends ConsumerWidget {
  const BudgetsScreen({super.key});

  void _openSheet(
    BuildContext context,
    List<dynamic> categories,
    List<BudgetEntity> budgets, {
    BudgetEntity? existing,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => _BudgetFormSheet(
        categories: categories,
        takenCategoryIds: budgets
            .where((b) => b.id != existing?.id)
            .map((b) => b.categoryId)
            .whereType<String>()
            .toSet(),
        existing: existing,
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final budgetsAsync = ref.watch(budgetsProvider);
    final spentMap = ref.watch(categorySpentThisMonthProvider);
    final categories = ref.watch(activeCategoriesProvider);
    final categoryMap = {for (var c in categories) c.id: c};
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final pal = context.palette;

    Color statusFor(double ratio) =>
        ratio >= 1 ? cs.error : (ratio >= 0.75 ? pal.warning : cs.primary);

    return AppStatusBar(
      child: Scaffold(
        body: Column(
          children: [
            budgetsAsync.maybeWhen(
              data: (budgets) => ScreenHeader(
                title: 'Budgets',
                subtitle: DateFormat('MMMM yyyy').format(DateTime.now()),
                leading: HeaderAction(
                  icon: Icons.arrow_back_rounded,
                  tooltip: 'Back',
                  onTap: () => Navigator.maybePop(context),
                ),
                actions: [
                  HeaderAction(
                    icon: Icons.add_rounded,
                    tooltip: 'Add budget',
                    active: true,
                    onTap: () => _openSheet(context, categories, budgets),
                  ),
                ],
              ),
              orElse: () => ScreenHeader(
                title: 'Budgets',
                leading: HeaderAction(
                  icon: Icons.arrow_back_rounded,
                  onTap: () => Navigator.maybePop(context),
                ),
              ),
            ),
            Expanded(
              child: budgetsAsync.when(
                loading: () => const Center(child: CircularProgressIndicator()),
                error: (err, _) => Center(child: Text('Error: $err')),
                data: (budgets) {
                  final totalBudgeted =
                      budgets.fold<int>(0, (s, b) => s + b.limitMinor);
                  final totalSpent = budgets.fold<int>(
                      0, (s, b) => s + (spentMap[b.categoryId] ?? 0));
                  final remaining = totalBudgeted - totalSpent;
                  final overall = totalBudgeted > 0
                      ? (totalSpent / totalBudgeted).clamp(0.0, 1.0)
                      : 0.0;
                  final isOver =
                      totalBudgeted > 0 && totalSpent > totalBudgeted;

                  final sorted = [...budgets]..sort((a, b) {
                      final ra = a.limitMinor > 0
                          ? (spentMap[a.categoryId] ?? 0) / a.limitMinor
                          : 0.0;
                      final rb = b.limitMinor > 0
                          ? (spentMap[b.categoryId] ?? 0) / b.limitMinor
                          : 0.0;
                      return rb.compareTo(ra);
                    });

                  return ListView(
                    padding: const EdgeInsets.only(bottom: 40),
                    children: [
                      // ── Overview hero ──────────────────────────────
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
                              color:
                                  pal.heroGradient.last.withValues(alpha: 0.3),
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
                                  'Total budgeted',
                                  style: tt.labelLarge?.copyWith(
                                      color: pal.onHero.withValues(alpha: 0.8)),
                                ),
                                const Spacer(),
                                if (totalBudgeted > 0)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: pal.onHero.withValues(alpha: 0.16),
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          isOver
                                              ? Icons.warning_amber_rounded
                                              : Icons.check_circle_rounded,
                                          size: 14,
                                          color: pal.onHero,
                                        ),
                                        const SizedBox(width: 5),
                                        Text(
                                          isOver ? 'Over budget' : 'On track',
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
                            const SizedBox(height: 4),
                            FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                CurrencyFormatter.format(totalBudgeted),
                                style: tt.headlineMedium?.copyWith(
                                  color: pal.onHero,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.4,
                                ),
                              ),
                            ),
                            const SizedBox(height: 16),
                            LinearProgressIndicator(
                              value: overall,
                              minHeight: 10,
                              borderRadius: BorderRadius.circular(5),
                              color: pal.onHero,
                              backgroundColor:
                                  pal.onHero.withValues(alpha: 0.25),
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Text(
                                  'Spent ${CurrencyFormatter.format(totalSpent)}',
                                  style: tt.bodySmall?.copyWith(
                                      color: pal.onHero.withValues(alpha: 0.8)),
                                ),
                                const Spacer(),
                                Text(
                                  isOver
                                      ? 'Over by ${CurrencyFormatter.format(-remaining)}'
                                      : '${CurrencyFormatter.format(remaining)} left',
                                  style: tt.bodySmall?.copyWith(
                                    color: pal.onHero,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),

                      Padding(
                        padding: const EdgeInsets.fromLTRB(20, 22, 20, 10),
                        child: Row(
                          children: [
                            Text('Category limits',
                                style: tt.titleMedium
                                    ?.copyWith(fontWeight: FontWeight.w800)),
                            const Spacer(),
                            Text('${budgets.length}',
                                style: tt.labelLarge
                                    ?.copyWith(color: cs.onSurfaceVariant)),
                          ],
                        ),
                      ),

                      if (budgets.isEmpty)
                        EmptyPanel(
                          icon: Icons.savings_rounded,
                          title: 'No category budgets yet',
                          message:
                              'Set a monthly limit for Food, Bills or Fuel and watch it fill up.',
                          actionLabel: 'Set a budget',
                          onAction: () =>
                              _openSheet(context, categories, budgets),
                        )
                      else ...[
                        for (final budget in sorted)
                          _BudgetCard(
                            budget: budget,
                            category: categoryMap[budget.categoryId],
                            spent: spentMap[budget.categoryId] ?? 0,
                            statusFor: statusFor,
                            onEdit: () => _openSheet(
                                context, categories, budgets,
                                existing: budget),
                            onDelete: () => ref
                                .read(budgetsProvider.notifier)
                                .deleteBudget(budget.id),
                          ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
                          child: AddRowTile(
                            label: 'Add budget',
                            onTap: () =>
                                _openSheet(context, categories, budgets),
                          ),
                        ),
                      ],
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

class _BudgetCard extends StatelessWidget {
  const _BudgetCard({
    required this.budget,
    required this.category,
    required this.spent,
    required this.statusFor,
    required this.onEdit,
    required this.onDelete,
  });

  final BudgetEntity budget;
  final dynamic category;
  final int spent;
  final Color Function(double) statusFor;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final dark = cs.brightness == Brightness.dark;

    final color =
        category != null ? Color(category.colorValue as int) : Colors.blueGrey;
    final ratio = budget.limitMinor > 0 ? spent / budget.limitMinor : 0.0;
    final over = spent > budget.limitMinor;
    final status = statusFor(ratio);
    final left = budget.limitMinor - spent;

    return Container(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 10),
      decoration: BoxDecoration(
        color: dark ? cs.surfaceContainer : cs.surfaceContainerLowest,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: over ? cs.error.withValues(alpha: 0.5) : cs.outlineVariant,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(22),
          onTap: onEdit,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 6, 16),
            child: Column(
              children: [
                Row(
                  children: [
                    CategoryBadge(
                      icon: AppCategoryIcons.getIcon(
                          (category?.iconKey as String?) ?? 'category'),
                      color: color,
                      size: 44,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            (category?.name as String?) ?? 'General',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: tt.titleSmall
                                ?.copyWith(fontWeight: FontWeight.w800),
                          ),
                          Text(
                            over
                                ? 'Over by ${CurrencyFormatter.format(-left)}'
                                : '${CurrencyFormatter.format(left)} left',
                            style: tt.bodySmall?.copyWith(
                              fontWeight: FontWeight.w600,
                              color: over ? cs.error : cs.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: status.withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '${(ratio * 100).round()}%',
                        style: tt.labelMedium?.copyWith(
                          color: status,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    PopupMenuButton<String>(
                      icon: Icon(Icons.more_vert_rounded,
                          size: 20, color: cs.onSurfaceVariant),
                      onSelected: (val) {
                        if (val == 'edit') onEdit();
                        if (val == 'delete') onDelete();
                      },
                      itemBuilder: (ctx) => const [
                        PopupMenuItem(value: 'edit', child: Text('Edit limit')),
                        PopupMenuItem(value: 'delete', child: Text('Delete')),
                      ],
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.only(right: 10),
                  child: Column(
                    children: [
                      const SizedBox(height: 14),
                      LinearProgressIndicator(
                        value: ratio.clamp(0.0, 1.0),
                        minHeight: 8,
                        borderRadius: BorderRadius.circular(4),
                        color: status,
                        backgroundColor: cs.surfaceContainerHighest,
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Text(
                            'Spent ${CurrencyFormatter.format(spent)}',
                            style: tt.labelSmall
                                ?.copyWith(color: cs.onSurfaceVariant),
                          ),
                          const Spacer(),
                          Text(
                            'Limit ${CurrencyFormatter.format(budget.limitMinor)}',
                            style: tt.labelSmall
                                ?.copyWith(color: cs.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Budget form sheet
// ─────────────────────────────────────────────────────────────────────────────

class _BudgetFormSheet extends ConsumerStatefulWidget {
  const _BudgetFormSheet({
    required this.categories,
    required this.takenCategoryIds,
    this.existing,
  });

  final List<dynamic> categories;
  final Set<String> takenCategoryIds;
  final BudgetEntity? existing;

  @override
  ConsumerState<_BudgetFormSheet> createState() => _BudgetFormSheetState();
}

class _BudgetFormSheetState extends ConsumerState<_BudgetFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _limitController;
  String? _categoryId;

  /// Expense categories that don't have a budget yet (or the one being edited).
  List<dynamic> get _available => widget.categories.where((c) {
        final okType =
            c.type == CategoryType.expense || c.type == CategoryType.both;
        return okType && !widget.takenCategoryIds.contains(c.id);
      }).toList();

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _limitController = TextEditingController(
      text: e != null && e.limitMinor > 0
          ? (e.limitMinor % 100 == 0
              ? (e.limitMinor ~/ 100).toString()
              : (e.limitMinor / 100).toStringAsFixed(2))
          : '',
    );
    _categoryId = e?.categoryId ??
        (_available.isNotEmpty ? _available.first.id as String : null);
  }

  @override
  void dispose() {
    _limitController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_categoryId == null) return;

    final limitMinor =
        ((double.tryParse(_limitController.text.trim()) ?? 0) * 100).round();

    final budget = BudgetEntity(
      id: widget.existing?.id ?? const Uuid().v4(),
      categoryId: _categoryId,
      limitMinor: limitMinor,
      period: BudgetPeriod.monthly,
    );

    await ref.read(budgetsProvider.notifier).setBudget(budget);
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final isEdit = widget.existing != null;
    final choices = isEdit
        ? widget.categories.where((c) => c.id == _categoryId).toList()
        : _available;

    return Form(
      key: _formKey,
      child: SheetForm(
        title: isEdit ? 'Edit budget' : 'Set a budget',
        submitLabel: isEdit ? 'Update budget' : 'Set budget',
        onSubmit: _submit,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const FormLabel('Category'),
            if (choices.isEmpty)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: cs.primaryContainer.withValues(alpha: 0.5),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Text(
                    'Every expense category already has a budget. Edit an existing one instead.'),
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final c in choices)
                    ChoicePill(
                      label: c.name as String,
                      icon: AppCategoryIcons.getIcon(c.iconKey as String),
                      color: Color(c.colorValue as int),
                      selected: _categoryId == c.id,
                      onTap: isEdit
                          ? () {}
                          : () => setState(() => _categoryId = c.id as String),
                    ),
                ],
              ),
            const SizedBox(height: 20),
            const FormLabel('Monthly limit'),
            TextFormField(
              controller: _limitController,
              autofocus: false,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(
                    RegExp(r'^\d{0,10}\.?\d{0,2}')),
              ],
              style: Theme.of(context)
                  .textTheme
                  .titleLarge
                  ?.copyWith(fontWeight: FontWeight.w800),
              decoration: const InputDecoration(
                hintText: '0',
                prefixIcon: Icon(Icons.savings_outlined),
              ),
              validator: (val) {
                final d = double.tryParse(val?.trim() ?? '');
                if (d == null || d <= 0) return 'Enter a valid budget limit';
                return null;
              },
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }
}
