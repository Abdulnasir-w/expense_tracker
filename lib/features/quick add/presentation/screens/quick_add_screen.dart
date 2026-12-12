import 'dart:ui' show FontFeature;

import 'package:expense_tracker/core/notification/alert.dart';
import 'package:expense_tracker/core/notification/reminder_coordinator.dart';
import 'package:expense_tracker/core/storage/app_prefs.dart';
import 'package:expense_tracker/core/theme/app_category_icons.dart';
import 'package:expense_tracker/core/theme/app_pallete.dart';
import 'package:expense_tracker/core/utils/currency_formatter.dart';
import 'package:expense_tracker/features/accounts/presentation/controllers/accounts_controller.dart';
import 'package:expense_tracker/features/categories/domain/entities/category_entity.dart';
import 'package:expense_tracker/features/categories/presentation/controllers/categories_controller.dart';
import 'package:expense_tracker/features/quick%20add/presentation/controller/quick_suggestions.dart';
import 'package:expense_tracker/features/quick%20add/presentation/widgets/reciept_scanner.dart';
import 'package:expense_tracker/features/transactions/domain/entities/transaction_entity.dart';
import 'package:expense_tracker/features/transactions/presentation/controllers/transaction_controller.dart';
import 'package:expense_tracker/features/transactions/presentation/model/transaction_prefill.dart';
import 'package:expense_tracker/features/transactions/presentation/screens/transaction_form_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';

/// Opens Quick Add full screen, above the bottom bar.
void showQuickAdd(BuildContext context, {bool income = false}) {
  Navigator.of(context, rootNavigator: true).push(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => QuickAddScreen(startAsIncome: income),
    ),
  );
}

/// The fastest way to log money: amount on a big keypad, tap a category,
/// save. Usual purchases are one tap ("Coffee 4.50"), learned from history.
class QuickAddScreen extends ConsumerStatefulWidget {
  const QuickAddScreen({super.key, this.startAsIncome = false});
  final bool startAsIncome;

  @override
  ConsumerState<QuickAddScreen> createState() => _QuickAddScreenState();
}

class _QuickAddScreenState extends ConsumerState<QuickAddScreen> {
  String _digits = '';
  late bool _income = widget.startAsIncome;
  String? _categoryId;
  String? _accountId;
  DateTime _date = DateTime.now();
  final _title = TextEditingController();
  bool _saving = false;
  int _nudge = 0; // bumps to replay the "enter an amount" animation

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  // ───────────────────────── amount entry ─────────────────────────

  int get _minor {
    final v = double.tryParse(_digits);
    return v == null ? 0 : CurrencyFormatter.toMinor(v);
  }

  void _key(String k) {
    HapticFeedback.selectionClick();
    setState(() {
      if (k == '⌫') {
        if (_digits.isNotEmpty)
          _digits = _digits.substring(0, _digits.length - 1);
        return;
      }
      if (k == '.') {
        if (_digits.contains('.')) return;
        _digits = _digits.isEmpty ? '0.' : '$_digits.';
        return;
      }
      if (_digits.contains('.')) {
        if (_digits.split('.')[1].length >= 2) return;
      } else if (_digits.length >= 9) {
        return;
      }
      if (_digits == '0') {
        _digits = k;
      } else {
        _digits += k;
      }
    });
  }

  String get _shown {
    if (_digits.isEmpty) return '0';
    final parts = _digits.split('.');
    final whole = NumberFormat.decimalPattern()
        .format(int.parse(parts[0].isEmpty ? '0' : parts[0]));
    return parts.length > 1 ? '$whole.${parts[1]}' : whole;
  }

  String _digitsFor(int minor) {
    final major = minor / 100;
    return major % 1 == 0 ? major.toInt().toString() : major.toStringAsFixed(2);
  }

  // ───────────────────────── actions ─────────────────────────

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 1)),
    );
    if (picked != null) setState(() => _date = picked);
  }

  DateTime get _when {
    final now = DateTime.now();
    final sameDay = _date.year == now.year &&
        _date.month == now.month &&
        _date.day == now.day;
    return sameDay ? now : DateTime(_date.year, _date.month, _date.day, 12);
  }

  Future<void> _save(
      List<CategoryEntity> categories, List<dynamic> accounts) async {
    if (_saving) return;
    if (_minor <= 0) {
      HapticFeedback.mediumImpact();
      setState(() => _nudge++);
      return;
    }
    final category = categories.where((c) => c.id == _categoryId).firstOrNull;
    final account = accounts.where((a) => a.id == _accountId).firstOrNull;
    if (category == null || account == null) return;

    setState(() => _saving = true);
    final id = const Uuid().v4();
    final now = DateTime.now();
    final title = _title.text.trim();
    final entity = TransactionEntity(
      id: id,
      type: _income ? TransactionType.income : TransactionType.expense,
      amountMinor: _minor,
      currencyCode: account.currencyCode as String,
      categoryId: category.id,
      accountId: account.id as String,
      toAccountId: null,
      date: _when,
      title: title.isEmpty ? category.name : title,
      note: null,
      recurringRuleId: null,
      createdAt: now,
      updatedAt: now,
    );

    final controller = ref.read(transactionControllerProvider.notifier);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    final shown = CurrencyFormatter.format(_minor, entity.currencyCode);

    await controller.addTransaction(entity);
    ref.read(appPrefsProvider).box.put('last_account_id', account.id);
    try {
      await ref.read(alertsProvider).checkAll();
      await ref.read(reminderCoordinatorProvider).sync();
    } catch (_) {}

    HapticFeedback.lightImpact();
    navigator.pop();
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        content: Text('${_income ? 'Received' : 'Spent'} $shown'),
        duration: const Duration(seconds: 4),
        action: SnackBarAction(
          label: 'UNDO',
          onPressed: () => controller.deleteTransaction(id),
        ),
      ),
    );
  }

  void _moreDetails() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => TransactionFormScreen(
          prefill: TransactionPrefill(
            type: _income ? TransactionType.income : TransactionType.expense,
            title: _title.text.trim().isEmpty ? null : _title.text.trim(),
            amountMinor: _minor > 0 ? _minor : null,
            date: _date,
            categoryId: _categoryId,
            accountId: _accountId,
          ),
        ),
      ),
    );
  }

  void _scan() {
    final rootContext = Navigator.of(context, rootNavigator: true).context;
    final container = ProviderScope.containerOf(context);
    Navigator.of(context).pop();
    scanReceiptFlow(rootContext, container);
  }

  void _useSuggestion(QuickSuggestion s) {
    HapticFeedback.selectionClick();
    setState(() {
      _title.text = s.title;
      _categoryId = s.categoryId;
      _accountId = s.accountId;
      _digits = _digitsFor(s.amountMinor);
    });
  }

  // ───────────────────────── build ─────────────────────────

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final pal = context.palette;
    final typeColor = _income ? pal.income : pal.expense;

    final allCategories = ref.watch(activeCategoriesProvider);
    final accounts = ref.watch(activeAccountsProvider);
    final usage = ref.watch(categoryUsageProvider);
    final suggestions = ref.watch(quickSuggestionsProvider(_income));

    final categories = allCategories
        .where((c) => _income
            ? (c.type == CategoryType.income || c.type == CategoryType.both)
            : (c.type == CategoryType.expense || c.type == CategoryType.both))
        .toList()
      ..sort((a, b) => (usage[b.id] ?? 0).compareTo(usage[a.id] ?? 0));

    // Sensible defaults: the usual category and the last account used.
    if (_categoryId == null || !categories.any((c) => c.id == _categoryId)) {
      _categoryId = categories.isNotEmpty ? categories.first.id : null;
    }
    if (_accountId == null || !accounts.any((a) => a.id == _accountId)) {
      final last =
          ref.read(appPrefsProvider).box.get('last_account_id') as String?;
      _accountId = accounts.any((a) => a.id == last)
          ? last
          : (accounts.isNotEmpty ? accounts.first.id : null);
    }
    final account = accounts.where((a) => a.id == _accountId).firstOrNull;
    final currency = account?.currencyCode ?? CurrencyFormatter.defaultCode;
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;

    final today = DateTime.now();
    bool sameDay(DateTime a, DateTime b) =>
        a.year == b.year && a.month == b.month && a.day == b.day;
    final isToday = sameDay(_date, today);
    final isYesterday = sameDay(_date, today.subtract(const Duration(days: 1)));

    return Scaffold(
      backgroundColor: cs.surface,
      body: SafeArea(
        child: Column(
          children: [
            // ── Top bar ───────────────────────────────────────
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 0),
              child: Row(
                children: [
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close_rounded),
                  ),
                  Expanded(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _TypeTab(
                          label: 'Expense',
                          selected: !_income,
                          color: pal.expense,
                          onTap: () => setState(() => _income = false),
                        ),
                        const SizedBox(width: 22),
                        _TypeTab(
                          label: 'Income',
                          selected: _income,
                          color: pal.income,
                          onTap: () => setState(() => _income = true),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Scan a receipt',
                    onPressed: _scan,
                    icon: const Icon(Icons.document_scanner_outlined),
                  ),
                ],
              ),
            ),

            // ── Scrollable middle ─────────────────────────────
            Expanded(
              child: SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Amount
                    TweenAnimationBuilder<double>(
                      key: ValueKey(_nudge),
                      tween: Tween(begin: _nudge == 0 ? 0 : 1, end: 0),
                      duration: const Duration(milliseconds: 380),
                      builder: (_, v, child) => Transform.translate(
                        offset: Offset(
                            v * 8 * ((v * 10).floor().isEven ? 1 : -1), 0),
                        child: child,
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 12, right: 6),
                            child: Text(
                              CurrencyFormatter.symbolFor(currency),
                              style: tt.titleLarge?.copyWith(
                                color: cs.onSurfaceVariant,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          Expanded(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(
                                _shown,
                                style: TextStyle(
                                  fontSize: 68,
                                  height: 1.1,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -1.5,
                                  fontFeatures: const [
                                    FontFeature.tabularFigures()
                                  ],
                                  color:
                                      _digits.isEmpty ? cs.outline : typeColor,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),

                    // When and where
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _Pill(
                            label: 'Today',
                            selected: isToday,
                            onTap: () =>
                                setState(() => _date = DateTime.now())),
                        _Pill(
                          label: 'Yesterday',
                          selected: isYesterday,
                          onTap: () => setState(() => _date =
                              DateTime.now().subtract(const Duration(days: 1))),
                        ),
                        _Pill(
                          icon: Icons.calendar_month_rounded,
                          label: (!isToday && !isYesterday)
                              ? DateFormat('d MMM').format(_date)
                              : 'Pick date',
                          selected: !isToday && !isYesterday,
                          onTap: _pickDate,
                        ),
                        if (accounts.length > 1)
                          PopupMenuButton<String>(
                            onSelected: (id) => setState(() => _accountId = id),
                            itemBuilder: (_) => [
                              for (final a in accounts)
                                PopupMenuItem(value: a.id, child: Text(a.name)),
                            ],
                            child: _Pill(
                              icon: Icons.account_balance_wallet_outlined,
                              label: account?.name ?? 'Account',
                              selected: false,
                              trailing: Icons.expand_more_rounded,
                            ),
                          ),
                      ],
                    ),

                    // Usual items
                    if (suggestions.isNotEmpty) ...[
                      const SizedBox(height: 22),
                      Text('YOUR USUAL',
                          style: tt.labelSmall?.copyWith(
                              color: cs.onSurfaceVariant,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 1.4)),
                      const SizedBox(height: 8),
                      SizedBox(
                        height: 40,
                        child: ListView.separated(
                          scrollDirection: Axis.horizontal,
                          itemCount: suggestions.length,
                          separatorBuilder: (_, __) => const SizedBox(width: 8),
                          itemBuilder: (_, i) {
                            final s = suggestions[i];
                            final cur = accounts
                                    .where((a) => a.id == s.accountId)
                                    .firstOrNull
                                    ?.currencyCode ??
                                currency;
                            return _Pill(
                              label:
                                  '${s.title}  ${CurrencyFormatter.formatCompact(s.amountMinor, cur)}',
                              selected: false,
                              onTap: () => _useSuggestion(s),
                            );
                          },
                        ),
                      ),
                    ],

                    // Category
                    const SizedBox(height: 22),
                    Text('CATEGORY',
                        style: tt.labelSmall?.copyWith(
                            color: cs.onSurfaceVariant,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.4)),
                    const SizedBox(height: 8),
                    SizedBox(
                      height: 44,
                      child: ListView.separated(
                        scrollDirection: Axis.horizontal,
                        itemCount: categories.length,
                        separatorBuilder: (_, __) => const SizedBox(width: 8),
                        itemBuilder: (_, i) {
                          final c = categories[i];
                          final color = Color(c.colorValue);
                          final selected = c.id == _categoryId;
                          return GestureDetector(
                            onTap: () {
                              HapticFeedback.selectionClick();
                              setState(() => _categoryId = c.id);
                            },
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 160),
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 14),
                              decoration: BoxDecoration(
                                color: selected
                                    ? color.withValues(alpha: 0.16)
                                    : Colors.transparent,
                                borderRadius: BorderRadius.circular(22),
                                border: Border.all(
                                  color: selected ? color : cs.outlineVariant,
                                  width: selected ? 1.6 : 1,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(AppCategoryIcons.getIcon(c.iconKey),
                                      size: 18,
                                      color: selected
                                          ? color
                                          : cs.onSurfaceVariant),
                                  const SizedBox(width: 8),
                                  Text(c.name,
                                      style: tt.labelLarge?.copyWith(
                                        fontWeight: selected
                                            ? FontWeight.w800
                                            : FontWeight.w600,
                                        color: selected
                                            ? cs.onSurface
                                            : cs.onSurfaceVariant,
                                      )),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),

                    // Note
                    const SizedBox(height: 18),
                    TextField(
                      controller: _title,
                      textCapitalization: TextCapitalization.sentences,
                      textInputAction: TextInputAction.done,
                      decoration: InputDecoration(
                        hintText: 'What was it for? (optional)',
                        prefixIcon: const Icon(Icons.notes_rounded, size: 20),
                        isDense: true,
                        suffixIcon: TextButton(
                          onPressed: _moreDetails,
                          child: const Text('More'),
                        ),
                      ),
                      onChanged: (v) {
                        // Learn from history while typing a known name.
                        final id = ref
                            .read(categorySuggesterProvider)
                            .suggest(title: v, income: _income);
                        if (id != null &&
                            id != _categoryId &&
                            categories.any((c) => c.id == id)) {
                          setState(() => _categoryId = id);
                        }
                      },
                    ),
                  ],
                ),
              ),
            ),

            // ── Keypad + save ─────────────────────────────────
            if (!keyboardOpen)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Column(
                  children: [
                    for (final row in const [
                      ['1', '2', '3'],
                      ['4', '5', '6'],
                      ['7', '8', '9'],
                      ['.', '0', '⌫'],
                    ])
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            for (final k in row)
                              Expanded(
                                child: Padding(
                                  padding:
                                      const EdgeInsets.symmetric(horizontal: 4),
                                  child: _Key(
                                    label: k,
                                    onTap: () => _key(k),
                                    onLongPress: k == '⌫'
                                        ? () => setState(() => _digits = '')
                                        : null,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 14),
              child: SizedBox(
                width: double.infinity,
                height: 56,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: typeColor,
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(18)),
                  ),
                  onPressed: _saving ? null : () => _save(categories, accounts),
                  child: Text(
                    _minor > 0
                        ? 'Save  ${CurrencyFormatter.format(_minor, currency)}'
                        : 'Enter an amount',
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ───────────────────────── pieces ─────────────────────────

class _TypeTab extends StatelessWidget {
  const _TypeTab({
    required this.label,
    required this.selected,
    required this.color,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 160),
              style: TextStyle(
                fontSize: 16,
                fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                color: selected ? cs.onSurface : cs.onSurfaceVariant,
              ),
              child: Text(label),
            ),
            const SizedBox(height: 4),
            AnimatedContainer(
              duration: const Duration(milliseconds: 160),
              width: selected ? 28 : 0,
              height: 3,
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    required this.selected,
    this.onTap,
    this.icon,
    this.trailing,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final IconData? icon;
  final IconData? trailing;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: selected
              ? cs.primaryContainer.withValues(alpha: 0.7)
              : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: selected ? cs.primary : cs.outlineVariant),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon,
                  size: 16, color: selected ? cs.primary : cs.onSurfaceVariant),
              const SizedBox(width: 6),
            ],
            Text(
              label,
              maxLines: 1,
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                    fontWeight: selected ? FontWeight.w800 : FontWeight.w600,
                    color: selected ? cs.onPrimaryContainer : cs.onSurface,
                  ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 2),
              Icon(trailing, size: 18, color: cs.onSurfaceVariant),
            ],
          ],
        ),
      ),
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({required this.label, required this.onTap, this.onLongPress});
  final String label;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final dark = cs.brightness == Brightness.dark;
    return Material(
      color: dark ? cs.surfaceContainerHigh : cs.surfaceContainer,
      borderRadius: BorderRadius.circular(18),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        onLongPress: onLongPress,
        child: SizedBox(
          height: 58,
          child: Center(
            child: label == '⌫'
                ? Icon(Icons.backspace_outlined, color: cs.onSurface)
                : Text(
                    label,
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.w600,
                      color: cs.onSurface,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}
