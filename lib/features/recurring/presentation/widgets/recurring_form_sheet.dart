import 'package:expense_tracker/core/di/providers.dart';
import 'package:expense_tracker/core/theme/app_pallete.dart';
import 'package:expense_tracker/features/settings/presentation/controllers/notification_setting_controller.dart';
import 'package:expense_tracker/shared/widgets/sheet_form.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/theme/app_category_icons.dart';
import '../../../../shared/widgets/form_kit.dart';
import '../../../categories/domain/entities/category_entity.dart';
import '../../../profile/presentation/widgets/profile_form_widget.dart';
import '../../domain/entities/recurring_rule_entity.dart';
import '../controllers/recurring_controller.dart';

String _cap(String s) => s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// Opens the add / edit sheet for a recurring rule.
void showRecurringForm(
  BuildContext context, {
  required List<dynamic> categories,
  required List<dynamic> accounts,
  RecurringRuleEntity? existing,
}) {
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    useRootNavigator: true,
    builder: (ctx) => RecurringFormSheet(
      categories: categories,
      accounts: accounts,
      existing: existing,
    ),
  );
}

class RecurringFormSheet extends ConsumerStatefulWidget {
  const RecurringFormSheet({
    super.key,
    required this.categories,
    required this.accounts,
    this.existing,
  });

  final List<dynamic> categories;
  final List<dynamic> accounts;
  final RecurringRuleEntity? existing;

  @override
  ConsumerState<RecurringFormSheet> createState() => _RecurringFormSheetState();
}

class _RecurringFormSheetState extends ConsumerState<RecurringFormSheet> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _amountController;
  late String _type;
  String _categoryId = '';
  late String _accountId;
  late RecurringFrequency _frequency;
  late DateTime _nextDueDate;
  late bool _autoAdd;

  List<dynamic> get _matching => widget.categories.where((c) {
        if (_type == 'income') {
          return c.type == CategoryType.income || c.type == CategoryType.both;
        }
        return c.type == CategoryType.expense || c.type == CategoryType.both;
      }).toList();

  String get _currency {
    for (final a in widget.accounts) {
      if (a.id == _accountId) return a.currencyCode as String;
    }
    return 'USD';
  }

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _titleController = TextEditingController(text: e?.title ?? '');
    _amountController = TextEditingController(
        text: e != null ? formatMinorInput(e.amountMinor) : '');
    _type = e?.type ?? 'expense';
    _accountId = e?.accountId ??
        (widget.accounts.isNotEmpty ? widget.accounts.first.id as String : '');
    _frequency = e?.frequency ?? RecurringFrequency.monthly;
    _nextDueDate =
        e?.nextDueDate ?? DateTime.now().add(const Duration(days: 30));
    _autoAdd = e?.autoAdd ?? false; // new rules ask first
    _categoryId = e?.categoryId ??
        (_matching.isNotEmpty ? _matching.first.id as String : '');
  }

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();
    super.dispose();
  }

  void _setType(String type) {
    setState(() {
      _type = type;
      if (!_matching.any((c) => c.id == _categoryId)) {
        _categoryId = _matching.isNotEmpty ? _matching.first.id as String : '';
      }
    });
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_categoryId.isEmpty || _accountId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Choose a category and an account')),
      );
      return;
    }

    final e = widget.existing;
    final rule = RecurringRuleEntity(
      id: e?.id ?? const Uuid().v4(),
      type: _type,
      amountMinor: parseMinor(_amountController.text),
      currencyCode: _currency,
      categoryId: _categoryId,
      accountId: _accountId,
      toAccountId: e?.toAccountId,
      title: _titleController.text.trim(),
      note: e?.note,
      frequency: _frequency,
      interval: e?.interval ?? 1,
      startDate: e?.startDate ?? DateTime.now(),
      endDate: e?.endDate,
      nextDueDate: _nextDueDate,
      isActive: e?.isActive ?? true,
      autoAdd: _autoAdd,
    );
    if (ref.read(notificationSettingsProvider).enabled) {
      await ref.read(notificationServiceProvider).requestPermission();
    }
    if (e != null) {
      await ref.read(recurringProvider.notifier).updateRule(rule);
    } else {
      await ref.read(recurringProvider.notifier).addRule(rule);
    }
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final pal = context.palette;
    final isEdit = widget.existing != null;
    final dark = cs.brightness == Brightness.dark;

    return Form(
      key: _formKey,
      child: SheetForm(
        title: isEdit ? 'Edit recurring rule' : 'New recurring rule',
        submitLabel: isEdit ? 'Save changes' : 'Create rule',
        onSubmit: _submit,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PillToggle(
              selected: _type == 'expense' ? 0 : 1,
              onChanged: (i) => _setType(i == 0 ? 'expense' : 'income'),
              options: [
                PillOption('Expense',
                    icon: Icons.north_east_rounded,
                    fg: pal.expense,
                    bg: pal.expenseContainer),
                PillOption('Income',
                    icon: Icons.south_west_rounded,
                    fg: pal.income,
                    bg: pal.incomeContainer),
              ],
            ),
            const SizedBox(height: 18),
            TextFormField(
              controller: _titleController,
              textCapitalization: TextCapitalization.words,
              decoration: const InputDecoration(
                labelText: 'Title',
                hintText: 'e.g. Netflix, Rent, Internet',
                prefixIcon: Icon(Icons.edit_outlined),
              ),
              validator: (val) => (val == null || val.trim().isEmpty)
                  ? 'Please enter a title'
                  : null,
            ),
            const SizedBox(height: 14),
            MoneyField(
              controller: _amountController,
              label: 'Amount',
              currencyCode: _currency,
              textInputAction: TextInputAction.done,
              validator: (val) {
                final d = double.tryParse(val?.trim() ?? '');
                if (d == null || d <= 0) return 'Enter a valid amount';
                return null;
              },
            ),
            const SizedBox(height: 18),
            const FormLabel('Repeats'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final f in RecurringFrequency.values)
                  ChoicePill(
                    label: _cap(f.name),
                    selected: _frequency == f,
                    onTap: () => setState(() => _frequency = f),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            const FormLabel('Category'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final c in _matching)
                  ChoicePill(
                    label: c.name as String,
                    icon: AppCategoryIcons.getIcon(c.iconKey as String),
                    color: Color(c.colorValue as int),
                    selected: _categoryId == c.id,
                    onTap: () => setState(() => _categoryId = c.id as String),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            const FormLabel('Charged to'),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final a in widget.accounts)
                  ChoicePill(
                    label: a.name as String,
                    icon: AppCategoryIcons.getIcon(a.iconKey as String),
                    color: Color(a.colorValue as int),
                    selected: _accountId == a.id,
                    onTap: () => setState(() => _accountId = a.id as String),
                  ),
              ],
            ),
            const SizedBox(height: 18),
            const FormLabel('Next billing date'),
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
                    initialDate: _nextDueDate,
                    firstDate: DateTime.now().subtract(const Duration(days: 30)),
                    lastDate: DateTime.now().add(const Duration(days: 365 * 5)),
                  );
                  if (picked != null) setState(() => _nextDueDate = picked);
                },
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  child: Row(
                    children: [
                      Icon(Icons.calendar_month_rounded, color: cs.primary),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          DateFormat('EEEE, d MMM yyyy').format(_nextDueDate),
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      Icon(Icons.edit_calendar_rounded,
                          color: cs.onSurfaceVariant),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Add automatically',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              subtitle: const Text(
                  'Off: we ask you to confirm each payment. On: it is recorded on the due date without asking.'),
              value: _autoAdd,
              onChanged: (v) => setState(() => _autoAdd = v),
            ),
            const SizedBox(height: 4),
          ],
        ),
      ),
    );
  }
}