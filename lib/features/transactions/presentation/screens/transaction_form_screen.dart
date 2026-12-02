import 'package:expense_tracker/core/notification/alert.dart';
import 'package:expense_tracker/core/theme/app_pallete.dart';
import 'package:expense_tracker/features/transactions/presentation/screens/reciept_viewer_screen.dart';
import 'package:expense_tracker/features/transactions/presentation/widgets/account_row.dart';
import 'package:expense_tracker/features/transactions/presentation/widgets/choice.dart';
import 'package:expense_tracker/features/transactions/presentation/widgets/receipt_row.dart';
import 'package:expense_tracker/features/transactions/presentation/widgets/source_tile.dart';
import 'package:expense_tracker/features/transactions/presentation/widgets/type_pill.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../../../../core/database/hive_service.dart';
import '../../../../core/notification/reminder_coordinator.dart';
import '../../../../core/storage/receipt_store.dart';
import '../../../../core/theme/app_category_icons.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../../shared/widgets/screen_header.dart';
import '../../../accounts/presentation/controllers/accounts_controller.dart';
import '../../../categories/presentation/controllers/categories_controller.dart';
import '../../../categories/domain/entities/category_entity.dart';
import '../../domain/entities/transaction_entity.dart';
import '../controllers/transaction_controller.dart';

/// Transfers are not income or expense, so they carry this reserved id
/// instead of a real category.
const kTransferCategoryId = 'transfer';

class TransactionFormScreen extends ConsumerStatefulWidget {
  final TransactionEntity? initialTransaction;
  final TransactionType defaultType;

  const TransactionFormScreen({
    super.key,
    this.initialTransaction,
    this.defaultType = TransactionType.expense,
  });

  @override
  ConsumerState<TransactionFormScreen> createState() =>
      _TransactionFormScreenState();
}

class _TransactionFormScreenState extends ConsumerState<TransactionFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _titleController;
  late final TextEditingController _amountController;
  late final TextEditingController _noteController;

  late TransactionType _type;
  String? _categoryId;
  String? _accountId;
  String? _toAccountId; // for transfers
  late DateTime _selectedDate;
  bool _isSaving = false;
  bool _hasUserEdits = false;

  // Receipts
  List<String> _receipts = [];
  List<String> _originalReceipts = [];

  bool get _isEditMode => widget.initialTransaction != null;

  @override
  void initState() {
    super.initState();
    final init = widget.initialTransaction;
    _type = init?.type ?? widget.defaultType;

    String amountText = '';
    if (init != null) {
      final major =
          CurrencyFormatter.toMajor(init.amountMinor, init.currencyCode);
      amountText =
          major % 1 == 0 ? major.toInt().toString() : major.toStringAsFixed(2);
      _originalReceipts = ref.read(receiptStoreProvider).get(init.id);
      _receipts = List.of(_originalReceipts);
    }

    _titleController = TextEditingController(text: init?.title ?? '');
    _amountController = TextEditingController(text: amountText);
    _noteController = TextEditingController(text: init?.note ?? '');

    _categoryId = init?.categoryId;
    _accountId = init?.accountId;
    _toAccountId = init?.toAccountId;
    _selectedDate = init?.date ?? DateTime.now();

    _titleController.addListener(_markEdited);
    _amountController.addListener(_markEdited);
    _noteController.addListener(_markEdited);
  }

  void _markEdited() {
    if (!_hasUserEdits) setState(() => _hasUserEdits = true);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2000),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (picked != null) {
      setState(() {
        _selectedDate = picked;
        _hasUserEdits = true;
      });
    }
  }

  void _setDate(DateTime d) {
    setState(() {
      _selectedDate = d;
      _hasUserEdits = true;
    });
  }

  String _currencyFor(List accounts) {
    for (final a in accounts) {
      if (a.id == _accountId) return a.currencyCode as String;
    }
    return CurrencyFormatter.defaultCode;
  }

  // ── Receipts ──────────────────────────────────────────────────────────

  Future<void> _addReceipt() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Add receipt',
                  style: Theme.of(ctx)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.w800)),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: SourceTile(
                      icon: Icons.photo_camera_rounded,
                      label: 'Camera',
                      onTap: () => Navigator.pop(ctx, ImageSource.camera),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: SourceTile(
                      icon: Icons.photo_library_rounded,
                      label: 'Gallery',
                      onTap: () => Navigator.pop(ctx, ImageSource.gallery),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
    if (source == null) return;

    final picked = await ImagePicker().pickImage(
      source: source,
      maxWidth: 1600,
      imageQuality: 80,
    );
    if (picked == null) return;
    final saved = await ref.read(receiptStoreProvider).importFile(picked.path);
    if (!mounted) return;
    setState(() {
      _receipts.add(saved);
      _hasUserEdits = true;
    });
  }

  void _openReceipt(int index) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ReceiptViewerScreen(
          paths: List.of(_receipts),
          initialIndex: index,
        ),
      ),
    );
  }

  /// Files picked in this session but never saved.
  Future<void> _cleanupUnsavedReceipts() => ref
      .read(receiptStoreProvider)
      .deleteFiles(_receipts.where((p) => !_originalReceipts.contains(p)));

  // ── Save / delete ─────────────────────────────────────────────────────

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_categoryId == null && _type != TransactionType.transfer) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a category')),
      );
      return;
    }
    if (_accountId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select an account')),
      );
      return;
    }
    if (_type == TransactionType.transfer && _toAccountId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a destination account')),
      );
      return;
    }

    setState(() => _isSaving = true);

    final currency = _currencyFor(ref.read(activeAccountsProvider));
    final amountMajor = double.parse(_amountController.text);
    final amountMinor = CurrencyFormatter.toMinor(amountMajor, currency);

    final now = DateTime.now();
    final entity = TransactionEntity(
      id: widget.initialTransaction?.id ?? const Uuid().v4(),
      type: _type,
      amountMinor: amountMinor,
      currencyCode: currency,
      categoryId: _type == TransactionType.transfer
          ? kTransferCategoryId
          : (_categoryId ?? HiveService.defaultCategoryIdOther),
      accountId: _accountId!,
      toAccountId: _type == TransactionType.transfer ? _toAccountId : null,
      date: _selectedDate,
      title: _titleController.text.trim(),
      note: _noteController.text.trim().isEmpty
          ? null
          : _noteController.text.trim(),
      createdAt: widget.initialTransaction?.createdAt ?? now,
      updatedAt: now,
    );

    final store = ref.read(receiptStoreProvider);
    if (_isEditMode) {
      await ref
          .read(transactionControllerProvider.notifier)
          .updateTransaction(entity);
    } else {
      await ref
          .read(transactionControllerProvider.notifier)
          .addTransaction(entity);
    }
    await store.set(entity.id, _receipts);
    await store
        .deleteFiles(_originalReceipts.where((p) => !_receipts.contains(p)));

    // Fire a budget alert if this pushed a category past 80% / 100%, and skip
    // today's daily nudge now that something has been logged.
    await ref.read(alertsProvider).checkAll();
    await ref.read(reminderCoordinatorProvider).sync();

    if (mounted) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
              _isEditMode ? 'Transaction updated ✓' : 'Transaction saved ✓'),
        ),
      );
    }
  }

  Future<void> _delete() async {
    final t = widget.initialTransaction;
    if (t == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Delete transaction?'),
        content: Text('"${t.title}" will be removed.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Delete')),
        ],
      ),
    );
    if (ok != true) return;
    final store = ref.read(receiptStoreProvider);
    await ref
        .read(transactionControllerProvider.notifier)
        .deleteTransaction(t.id);
    await store.removeAll(t.id);
    if (!mounted) return;
    setState(() => _hasUserEdits = false);
    Navigator.pop(context);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Deleted "${t.title}"')),
    );
  }

  Future<bool> _onWillPop() async {
    if (!_hasUserEdits) return true;
    final discard = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Discard changes?'),
        content: const Text('You have unsaved changes. Discard and leave?'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Keep editing')),
          FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Discard')),
        ],
      ),
    );
    return discard ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final tt = Theme.of(context).textTheme;
    final pal = context.palette;
    final dark = cs.brightness == Brightness.dark;

    final categories = ref.watch(activeCategoriesProvider);
    final accounts = ref.watch(activeAccountsProvider);

    // Default account if not selected
    if (_accountId == null && accounts.isNotEmpty) {
      _accountId = accounts.first.id;
    }

    // Categories only apply to income/expense (never to transfers)
    final matchingCategories = categories.where((c) {
      if (_type == TransactionType.income) {
        return c.type == CategoryType.income || c.type == CategoryType.both;
      } else if (_type == TransactionType.expense) {
        return c.type == CategoryType.expense || c.type == CategoryType.both;
      }
      return false;
    }).toList();

    if (_type != TransactionType.transfer) {
      if (_categoryId != null &&
          !matchingCategories.any((c) => c.id == _categoryId)) {
        _categoryId =
            matchingCategories.isNotEmpty ? matchingCategories.first.id : null;
      } else if (_categoryId == null && matchingCategories.isNotEmpty) {
        _categoryId = matchingCategories.first.id;
      }
    }

    final typeColor = switch (_type) {
      TransactionType.income => pal.income,
      TransactionType.transfer => cs.primary,
      _ => pal.expense,
    };
    final typeContainer = switch (_type) {
      TransactionType.income => pal.incomeContainer,
      TransactionType.transfer => cs.primaryContainer,
      _ => pal.expenseContainer,
    };
    final onType =
        ThemeData.estimateBrightnessForColor(typeColor) == Brightness.dark
            ? Colors.white
            : const Color(0xFF0B1220);
    final typeLabel = switch (_type) {
      TransactionType.income => 'Income',
      TransactionType.transfer => 'Transfer',
      _ => 'Expense',
    };
    final currency = _currencyFor(accounts);

    final today = DateTime.now();
    final yesterday = DateTime(today.year, today.month, today.day - 1);
    final isToday = _isSameDay(_selectedDate, today);
    final isYesterday = _isSameDay(_selectedDate, yesterday);
    final isCustomDate = !isToday && !isYesterday;

    return PopScope(
      canPop: !_hasUserEdits,
      onPopInvokedWithResult: (didPop, result) async {
        if (!didPop) {
          final navigator = Navigator.of(context);
          final discard = await _onWillPop();
          if (discard) {
            await _cleanupUnsavedReceipts();
            navigator.pop();
          }
        }
      },
      child: AppStatusBar(
        child: Scaffold(
          body: Column(
            children: [
              ScreenHeader(
                title: _isEditMode ? 'Edit transaction' : 'New transaction',
                actions: [
                  if (_isEditMode) ...[
                    HeaderAction(
                      icon: Icons.delete_outline_rounded,
                      tooltip: 'Delete',
                      onTap: _delete,
                    ),
                    const SizedBox(width: 10),
                  ],
                  HeaderAction(
                    icon: Icons.close_rounded,
                    tooltip: 'Close',
                    onTap: () => Navigator.maybePop(context),
                  ),
                ],
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // ── Type switcher ─────────────────────────────
                        Container(
                          padding: const EdgeInsets.all(4),
                          decoration: BoxDecoration(
                            color: dark
                                ? cs.surfaceContainerLow
                                : cs.surfaceContainer,
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Row(
                            children: [
                              TypePill(
                                label: 'Expense',
                                icon: Icons.north_east_rounded,
                                active: _type == TransactionType.expense,
                                fg: pal.expense,
                                bg: pal.expenseContainer,
                                onTap: () => setState(() {
                                  _type = TransactionType.expense;
                                  _hasUserEdits = true;
                                }),
                              ),
                              TypePill(
                                label: 'Income',
                                icon: Icons.south_west_rounded,
                                active: _type == TransactionType.income,
                                fg: pal.income,
                                bg: pal.incomeContainer,
                                onTap: () => setState(() {
                                  _type = TransactionType.income;
                                  _hasUserEdits = true;
                                }),
                              ),
                              TypePill(
                                label: 'Transfer',
                                icon: Icons.swap_horiz_rounded,
                                active: _type == TransactionType.transfer,
                                fg: cs.primary,
                                bg: cs.primaryContainer,
                                onTap: () => setState(() {
                                  _type = TransactionType.transfer;
                                  _hasUserEdits = true;
                                }),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),

                        // ── Big amount ────────────────────────────────
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 250),
                          padding: const EdgeInsets.fromLTRB(20, 20, 20, 14),
                          decoration: BoxDecoration(
                            color: typeContainer.withValues(
                                alpha: dark ? 0.55 : 1),
                            borderRadius: BorderRadius.circular(28),
                          ),
                          child: Column(
                            children: [
                              Text(
                                '$typeLabel amount',
                                style: tt.labelLarge?.copyWith(
                                  color: typeColor,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    CurrencyFormatter.symbolFor(currency),
                                    style: tt.titleLarge?.copyWith(
                                      color: typeColor.withValues(alpha: 0.8),
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Flexible(
                                    child: ConstrainedBox(
                                      constraints:
                                          const BoxConstraints(maxWidth: 220),
                                      child: TextFormField(
                                        controller: _amountController,
                                        autofocus: !_isEditMode,
                                        textAlign: TextAlign.center,
                                        keyboardType: const TextInputType
                                            .numberWithOptions(decimal: true),
                                        style: tt.displayMedium?.copyWith(
                                          color: typeColor,
                                          fontWeight: FontWeight.w800,
                                        ),
                                        cursorColor: typeColor,
                                        decoration: InputDecoration(
                                          border: InputBorder.none,
                                          enabledBorder: InputBorder.none,
                                          focusedBorder: InputBorder.none,
                                          errorBorder: InputBorder.none,
                                          focusedErrorBorder: InputBorder.none,
                                          filled: false,
                                          contentPadding: EdgeInsets.zero,
                                          hintText: '0',
                                          hintStyle: tt.displayMedium?.copyWith(
                                            color: typeColor.withValues(
                                                alpha: 0.35),
                                            fontWeight: FontWeight.w800,
                                          ),
                                        ),
                                        validator: (v) {
                                          if (v == null || v.isEmpty) {
                                            return 'Enter an amount';
                                          }
                                          final n = double.tryParse(v);
                                          if (n == null || n <= 0) {
                                            return 'Enter a valid amount';
                                          }
                                          return null;
                                        },
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              Text(
                                currency,
                                style: tt.labelSmall?.copyWith(
                                  color: typeColor.withValues(alpha: 0.7),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 22),

                        // ── Title ─────────────────────────────────────
                        const _Label('What was it for?'),
                        TextFormField(
                          controller: _titleController,
                          textCapitalization: TextCapitalization.sentences,
                          textInputAction: TextInputAction.next,
                          decoration: const InputDecoration(
                            hintText: 'e.g. Groceries, Salary, Savings',
                            prefixIcon: Icon(Icons.edit_outlined),
                          ),
                          validator: (v) => v == null || v.trim().isEmpty
                              ? 'Enter a title'
                              : null,
                        ),
                        const SizedBox(height: 22),

                        // ── Category (income / expense only) ──────────
                        if (_type != TransactionType.transfer) ...[
                          const _Label('Category'),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: matchingCategories.map((c) {
                              return Choice(
                                label: c.name,
                                icon: AppCategoryIcons.getIcon(c.iconKey),
                                color: Color(c.colorValue),
                                selected: _categoryId == c.id,
                                onTap: () => setState(() {
                                  _categoryId = c.id;
                                  _hasUserEdits = true;
                                }),
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 22),
                        ] else ...[
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: cs.primaryContainer
                                  .withValues(alpha: dark ? 0.3 : 0.5),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.info_outline_rounded,
                                    size: 18, color: cs.primary),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    'A transfer moves money between your own accounts. '
                                    'It is not an expense or income, so it never changes your spending totals or budgets.',
                                    style: tt.bodySmall
                                        ?.copyWith(color: cs.onSurfaceVariant),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 22),
                        ],

                        // ── Accounts ──────────────────────────────────
                        _Label(_type == TransactionType.transfer
                            ? 'From account'
                            : 'Account'),
                        AccountRow(
                          accounts: accounts,
                          selectedId: _accountId,
                          onSelect: (id) => setState(() {
                            _accountId = id;
                            if (_toAccountId == id) _toAccountId = null;
                            _hasUserEdits = true;
                          }),
                        ),
                        if (_type == TransactionType.transfer) ...[
                          const SizedBox(height: 16),
                          const _Label('To account'),
                          AccountRow(
                            accounts: accounts
                                .where((a) => a.id != _accountId)
                                .toList(),
                            selectedId: _toAccountId,
                            onSelect: (id) => setState(() {
                              _toAccountId = id;
                              _hasUserEdits = true;
                            }),
                          ),
                        ],
                        const SizedBox(height: 22),

                        // ── Date ──────────────────────────────────────
                        const _Label('Date'),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            Choice(
                              label: 'Today',
                              icon: Icons.today_rounded,
                              color: cs.primary,
                              selected: isToday,
                              onTap: () => _setDate(DateTime.now()),
                            ),
                            Choice(
                              label: 'Yesterday',
                              icon: Icons.history_rounded,
                              color: cs.primary,
                              selected: isYesterday,
                              onTap: () => _setDate(yesterday),
                            ),
                            Choice(
                              label: isCustomDate
                                  ? DateFormat('d MMM yyyy')
                                      .format(_selectedDate)
                                  : 'Pick a date',
                              icon: Icons.calendar_month_rounded,
                              color: cs.primary,
                              selected: isCustomDate,
                              onTap: _pickDate,
                            ),
                          ],
                        ),
                        const SizedBox(height: 22),

                        // ── Receipt ───────────────────────────────────
                        const _Label('Receipt (optional)'),
                        ReceiptRow(
                          paths: _receipts,
                          canAdd:
                              _receipts.length < ReceiptStore.maxPerTransaction,
                          onAdd: _addReceipt,
                          onOpen: _openReceipt,
                          onRemove: (i) => setState(() {
                            _receipts.removeAt(i);
                            _hasUserEdits = true;
                          }),
                        ),
                        const SizedBox(height: 22),

                        // ── Note ──────────────────────────────────────
                        const _Label('Note (optional)'),
                        TextFormField(
                          controller: _noteController,
                          maxLines: 2,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: const InputDecoration(
                            hintText: 'Add a few details',
                            prefixIcon: Icon(Icons.notes_rounded),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              // ── Pinned save bar ─────────────────────────────────────
              Container(
                padding: EdgeInsets.fromLTRB(
                    16, 12, 16, 12 + MediaQuery.paddingOf(context).bottom),
                decoration: BoxDecoration(
                  color: cs.surface,
                  border: Border(top: BorderSide(color: cs.outlineVariant)),
                ),
                child: SizedBox(
                  height: 56,
                  child: FilledButton.icon(
                    onPressed: _isSaving ? null : _save,
                    icon: _isSaving
                        ? SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: onType),
                          )
                        : const Icon(Icons.check_rounded),
                    label: Text(
                      _isSaving
                          ? 'Saving…'
                          : (_isEditMode
                              ? 'Update $typeLabel'
                              : 'Save $typeLabel'),
                    ),
                    style: FilledButton.styleFrom(
                      backgroundColor: typeColor,
                      foregroundColor: onType,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ───────────────────────── pieces ─────────────────────────

class _Label extends StatelessWidget {
  const _Label(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(left: 4, bottom: 10),
        child: Text(
          text,
          style: Theme.of(context)
              .textTheme
              .labelLarge
              ?.copyWith(fontWeight: FontWeight.w800),
        ),
      );
}
